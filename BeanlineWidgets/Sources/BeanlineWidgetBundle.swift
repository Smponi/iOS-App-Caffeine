import SwiftUI
import WidgetKit

@main
struct BeanlineWidgetBundle: WidgetBundle {
    var body: some Widget {
        NowWidget()
        BeanlineLiveActivity()
        QuickLogControl()
        ChooseDrinkControl()
    }
}
