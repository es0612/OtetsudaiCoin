//
//  SkeletonViews.swift
//  OtetsudaiCoin
//
//  Created on 2025/07/10
//

import SwiftUI

/// スケルトンローディング画面のコンポーネント
struct SkeletonViews {
    
    // MARK: - Base Skeleton Components
    
    /// 基本的なスケルトンビュー
    struct SkeletonBox: View {
        let width: CGFloat?
        let height: CGFloat
        let cornerRadius: CGFloat
        
        @State private var isAnimating = false
        
        init(width: CGFloat? = nil, height: CGFloat, cornerRadius: CGFloat = AppRadius.small) {
            self.width = width
            self.height = height
            self.cornerRadius = cornerRadius
        }
        
        var body: some View {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.gray.opacity(0.1),
                            Color.gray.opacity(0.3),
                            Color.gray.opacity(0.1)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: width, height: height)
                .cornerRadius(cornerRadius)
                .scaleEffect(x: isAnimating ? 1.0 : 0.95, y: 1.0, anchor: .leading)
                .opacity(isAnimating ? 1.0 : 0.6)
                .animation(
                    Animation.easeInOut(duration: 1.2)
                        .repeatForever(autoreverses: true),
                    value: isAnimating
                )
                .onAppear {
                    isAnimating = true
                }
        }
    }
    
    /// 円形のスケルトンビュー
    struct SkeletonCircle: View {
        let size: CGFloat
        @State private var isAnimating = false
        
        var body: some View {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.gray.opacity(0.1),
                            Color.gray.opacity(0.3),
                            Color.gray.opacity(0.1)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
                .scaleEffect(isAnimating ? 1.05 : 0.95)
                .opacity(isAnimating ? 1.0 : 0.6)
                .animation(
                    Animation.easeInOut(duration: 1.0)
                        .repeatForever(autoreverses: true),
                    value: isAnimating
                )
                .onAppear {
                    isAnimating = true
                }
        }
    }
    
    /// テキスト行のスケルトンビュー
    struct SkeletonTextLine: View {
        let width: CGFloat?
        let height: CGFloat
        
        init(width: CGFloat? = nil, height: CGFloat = 16) {
            self.width = width
            self.height = height
        }
        
        var body: some View {
            SkeletonBox(width: width, height: height, cornerRadius: height / 2)
        }
    }
    
    // MARK: - Screen-specific Skeletons
    
    /// ホーム画面用スケルトン。本物と同じ、上の帯と子どもの札の形で待つ
    struct HomeViewSkeleton: View {
        var body: some View {
            VStack(spacing: AppSpacing.lg) {
                HomeBandShape()
                    .fill(AccessibilityColors.homeBand)
                    .frame(height: 320)
                    .background(alignment: .top) {
                        AccessibilityColors.homeBand
                            .frame(height: 200)
                            .ignoresSafeArea(edges: .top)
                    }
                
                ForEach(0..<2, id: \.self) { _ in
                    HStack {
                        VStack(alignment: .leading, spacing: AppSpacing.md) {
                            SkeletonTextLine(width: 120, height: 20)
                            SkeletonTextLine(width: 90, height: 28)
                        }
                        Spacer()
                        SkeletonCircle(size: 48)
                    }
                    .padding(AppSpacing.xl)
                    .background(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(AccessibilityColors.cardBackgroundGrouped)
                    )
                    .padding(.horizontal, DeviceInfo.contentPadding)
                }
                
                Spacer()
            }
        }
    }
}
