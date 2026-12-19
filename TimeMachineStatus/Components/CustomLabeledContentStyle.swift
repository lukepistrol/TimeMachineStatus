//
//  CustomLabeledContentStyle.swift
//  TimeMachineStatus
//
//  Created by Lukas Pistrol on 2023-11-10.
//        
//  Copyright © 2023 Lukas Pistrol. All rights reserved.
//        
//  See LICENSE.md for license information.
//  

import SwiftUI

/// Row layout like macOS System Settings: label leading in regular weight without a
/// colon and never wrapping; value trailing in secondary color, wrapping if needed.
struct CustomLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            configuration.label
                .foregroundStyle(.primary)
                .lineLimit(1)
                .fixedSize()
            Spacer(minLength: 0)
            configuration.content
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }
}

/// Groups rows in one card with separators between them, like a grouped form section.
struct InfoCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group(subviews: content) { subviews in
                ForEach(subviews.indices, id: \.self) { index in
                    if index > 0 {
                        Divider()
                            .padding(.leading, 10)
                    }
                    subviews[index]
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                }
            }
        }
        .card(.background.secondary)
    }
}

extension LabeledContentStyle where Self == CustomLabeledContentStyle {
    static var custom: CustomLabeledContentStyle {
        CustomLabeledContentStyle()
    }
}
