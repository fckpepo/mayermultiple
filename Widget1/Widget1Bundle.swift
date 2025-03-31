//
//  Widget1Bundle.swift
//  Widget1
//
//  Created by Pedro Mietto on 25/03/25.
//

import WidgetKit
import SwiftUI

struct Widget1Bundle: WidgetBundle {
    var body: some Widget {
        MayerMultipleWidget()
        Widget1Control()
        Widget1LiveActivity()
    }
}
