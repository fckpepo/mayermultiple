//
//  SharedModels.swift
//  MayerMultiple3
//
//  Created by Pedro Mietto on 13/08/25.
//

import Foundation

struct CryptoState: Codable {
    var btcUSD: Double = 0.0
    var btcBRL: Double = 0.0
    var mayerMultiple: Double = 0.0
    var recommendation: String = "HODL"
    var lastUpdated: Date? = nil
}
