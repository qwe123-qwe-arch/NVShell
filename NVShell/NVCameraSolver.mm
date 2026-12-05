#import "NVCameraSolver.h"

#import <opencv2/core.hpp>
#import <opencv2/imgproc.hpp>
#import <opencv2/features2d.hpp>
#import <opencv2/calib3d.hpp>
#import <opencv2/videoio.hpp>
#import <vector>
#import <cmath>

@implementation NVReconstructResult
@end

@implementation NVCameraSolver

+ (NVReconstructResult *)reconstructVideo:(NSString *)path
                                maxFrames:(NSInteger)maxFrames
                                 progress:(void (^)(double))progress {
    NVReconstructResult *result = [NVReconstructResult new];
    result.cameraPath = @[];
    result.points = @[];
    result.framesUsed = 0;
    result.inlierRatio = 0;
    result.message = @"未开始";

    const char *filePath = [[path copy] UTF8String];
    cv::String cvPath(filePath);
    cv::VideoCapture cap;
    cap.open(cvPath);
    if (!cap.isOpened()) {
        result.message = @"无法打开视频";
        return result;
    }

    cv::Ptr<cv::ORB> orb = cv::ORB::create(2000);
    cv::Mat prevDesc;
    std::vector<cv::Point2f> prevPts;
    cv::Mat prevR = cv::Mat::eye(3, 3, CV_64F);
    cv::Mat prevT = cv::Mat::zeros(3, 1, CV_64F);

    cv::Mat R = cv::Mat::eye(3, 3, CV_64F);
    cv::Mat T = cv::Mat::zeros(3, 1, CV_64F);

    std::vector<float> pathXYZ;
    std::vector<float> cloudXYZ;
    pathXYZ.push_back(0.0f);
    pathXYZ.push_back(0.0f);
    pathXYZ.push_back(0.0f);

    cv::Mat frame;
    cv::Mat gray;
    NSInteger index = 0;
    NSInteger usable = 0;
    double inlierSum = 0;
    NSInteger inlierFrames = 0;

    while (cap.read(frame)) {
        if (frame.empty()) break;
        if (maxFrames > 0 && index >= maxFrames) break;

        cv::cvtColor(frame, gray, cv::COLOR_BGR2GRAY);

        std::vector<cv::KeyPoint> keypoints;
        cv::Mat desc;
        orb->detectAndCompute(gray, cv::noArray(), keypoints, desc);

        if (!prevDesc.empty() && !desc.empty() && desc.type() == prevDesc.type()) {
            cv::BFMatcher matcher(cv::NORM_HAMMING);
            std::vector<std::vector<cv::DMatch>> knn;
            matcher.knnMatch(prevDesc, desc, knn, 2);

            std::vector<cv::Point2f> p1;
            std::vector<cv::Point2f> p2;
            for (size_t i = 0; i < knn.size(); i++) {
                if (knn[i].size() < 2) continue;
                if (knn[i][0].distance < 0.75f * knn[i][1].distance) {
                    p1.push_back(prevPts[knn[i][0].queryIdx]);
                    p2.push_back(keypoints[knn[i][0].trainIdx].pt);
                }
            }

            if (p1.size() >= 12) {
                double focal = 0.9 * frame.cols;
                cv::Mat K = (cv::Mat_<double>(3, 3) << focal, 0, frame.cols / 2.0,
                             0, focal, frame.rows / 2.0,
                             0, 0, 1);

                cv::Mat maskE;
                cv::Mat E = cv::findEssentialMat(p1, p2, K, cv::RANSAC, 0.999, 1.0, maskE);

                if (!E.empty()) {
                    cv::Mat Rrel, trel, maskPose;
                    int inliers = cv::recoverPose(E, p1, p2, K, Rrel, trel, maskPose);
                    if (inliers > 15) {
                        cv::Mat RrelD, trelD;
                        Rrel.convertTo(RrelD, CV_64F);
                        trel.convertTo(trelD, CV_64F);

                        cv::Mat newR = RrelD * R;
                        cv::Mat newT = RrelD * T + trelD;

                        cv::Mat Rt1, Rt2;
                        cv::hconcat(prevR, prevT, Rt1);
                        cv::hconcat(newR, newT, Rt2);
                        cv::Mat P1 = K * Rt1;
                        cv::Mat P2 = K * Rt2;

                        std::vector<cv::Point2f> in1;
                        std::vector<cv::Point2f> in2;
                        for (size_t i = 0; i < p1.size(); i++) {
                            if (maskPose.at<uchar>((int)i, 0)) {
                                in1.push_back(p1[i]);
                                in2.push_back(p2[i]);
                            }
                        }

                        if (in1.size() >= 8) {
                            cv::Mat pts4D;
                            cv::triangulatePoints(P1, P2, in1, in2, pts4D);
                            for (int c = 0; c < pts4D.cols; c += 2) {
                                cv::Vec4d h = pts4D.col(c);
                                if (fabs(h[3]) < 1e-6) continue;
                                double x = h[0] / h[3];
                                double y = h[1] / h[3];
                                double z = h[2] / h[3];
                                if (z <= 0) continue;
                                if (z > 300) continue;
                                cloudXYZ.push_back((float)x);
                                cloudXYZ.push_back((float)y);
                                cloudXYZ.push_back((float)z);
                                if (cloudXYZ.size() > 9000) break;
                            }
                        }

                        cv::Mat center = -newR.t() * newT;
                        pathXYZ.push_back((float)center.at<double>(0));
                        pathXYZ.push_back((float)center.at<double>(1));
                        pathXYZ.push_back((float)center.at<double>(2));

                        prevR = newR;
                        prevT = newT;
                        R = newR;
                        T = newT;

                        inlierSum += (double)inliers / (double)p1.size();
                        inlierFrames += 1;
                        usable += 1;
                    }
                }
            }
        }

        prevDesc = desc;
        prevPts.clear();
        for (size_t i = 0; i < keypoints.size(); i++) {
            prevPts.push_back(keypoints[i].pt);
        }
        if (prevDesc.empty()) {
            prevPts.clear();
        }

        index += 1;
        if (progress && index % 3 == 0) {
            double total = maxFrames > 0 ? (double)maxFrames : 300.0;
            progress(MIN(1.0, (double)index / total));
        }
    }

    NSMutableArray<NSNumber *> *pathArray = [NSMutableArray array];
    for (size_t i = 0; i < pathXYZ.size(); i++) {
        [pathArray addObject:@(pathXYZ[i])];
    }
    NSMutableArray<NSNumber *> *cloudArray = [NSMutableArray array];
    for (size_t i = 0; i < cloudXYZ.size(); i++) {
        [cloudArray addObject:@(cloudXYZ[i])];
    }

    result.cameraPath = pathArray;
    result.points = cloudArray;
    result.framesUsed = usable;
    result.inlierRatio = inlierFrames > 0 ? inlierSum / (double)inlierFrames : 0;
    result.message = usable >= 2 ? @"完成" : @"匹配点不足，换一段有平移的镜头";

    if (progress) progress(1.0);
    return result;
}

@end
