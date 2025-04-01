
import WidgetKit
import SwiftUI

@main
struct MayerMultipleWidgetsBundle: WidgetBundle {
    var body: some Widget {
        Widget1()
        Widget2()
        Widget3()
        LockWidget1()
        LockWidget2()
        LockWidget3()
    }
}
