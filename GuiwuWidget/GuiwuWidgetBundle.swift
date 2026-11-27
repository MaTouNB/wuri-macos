import SwiftUI
import WidgetKit

@main
struct GuiwuWidgetBundle: WidgetBundle {
    var body: some Widget {
        GuiwuWidget()
        ItemCardsWidget()
        EquipmentListWidget()
        EquipmentWallWidget()
        EquipmentDeskWidget()
        EquipmentSetsWidget()
    }
}

