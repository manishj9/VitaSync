//
//  MetricCardView.swift
//  VitaSyncApp
//
//  Created by Manish Jawale on 19/03/26.
//

import SwiftUI

struct MetricCardView: View {
    let label: String
    let value: String
    let unit: String
    let trend: String
    let trendUp: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.vitaMicro)
                .foregroundStyle(.tertiary)
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text(value)
                    .font(.vitaStat())
                Text(unit)
                    .font(.vitaCaption)
                    .foregroundStyle(.secondary)
            }

            Text(trend)
                .font(.vitaCaption)
                .foregroundStyle(trendUp ? Color.vitaMint : Color.vitaNegative)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.separator, lineWidth: 0.5))
        
    }
}
