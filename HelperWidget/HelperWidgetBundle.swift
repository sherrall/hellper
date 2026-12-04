import WidgetKit
import SwiftUI

/// Widget 入口：仅一个静态配置的轮图 Widget，支持 systemSmall / systemMedium 两个 family。
@main
struct HelperWidgetBundle: WidgetBundle {
    var body: some Widget {
        HelperWidget()
    }
}
