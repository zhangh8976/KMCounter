TestBluetoothLogic() {
  for i, value in [0, 1, 20, 59, 100]
    AssertEq(NormalizeBluetoothBattery(value), value, "Bluetooth preserves reported percent " value)
  for i, value in [-1, 101, 255, "", "oops", 1.5]
    AssertEq(NormalizeBluetoothBattery(value), -1, "Invalid battery is unknown, never zero")
  AssertTrue(BluetoothConnected(0x20, 8), "Classic Bluetooth connected flag")
  AssertTrue(BluetoothConnected(0x01000000, 8), "BLE connected flag")
  AssertTrue(!BluetoothConnected(8, 8), "Paired is not connected")
  AssertTrue(!BluetoothConnected(-1, 8), "Missing connection flags do not invent a connection")
  AssertTrue(!BluetoothConnected(0x20, 0x02000008), "Disconnected devnode overrides cached connected flag")
  AssertTrue(!BluetoothConnected(0x20, 0x408), "Problem device is not usable")
  AssertTrue(!BluetoothConnected(0x20, 0), "Stopped device is not usable")
  AssertTrue(BluetoothBatteryDue("", 10), "New connection reads battery immediately")
  AssertTrue(!BluetoothBatteryDue({readTick:100}, 3600099), "No battery polling before one hour")
  AssertTrue(BluetoothBatteryDue({readTick:100}, 3600100), "Battery polling is due at one hour")
  a := {id:"A",name:"Same name",battery:20}, b := {id:"B",name:"Same name",battery:0}
  AssertEq(SelectedBluetoothKeyboard([a,b], "B").id, "B", "Selection uses identity, not device name")
  AssertEq(SelectedBluetoothKeyboard([a], "B").id, "A", "Disconnected preference falls back to connected device")
  AssertEq(SelectedBluetoothKeyboard([a,b], "B").id, "B", "Preferred keyboard is restored on reconnection")
  AssertTrue(!IsObject(SelectedBluetoothKeyboard([], "B")), "Empty list has no stale device")
}

TestBluetoothLayout() {
  global
  savedDevices := BluetoothDevices, savedError := BluetoothError
  GuiControlGet, bt, 1:Pos, BluetoothStatus
  GuiControlGet, legend, 1:Pos, QuickStats
  AssertEq(btX, StatsPanelX, "Bluetooth row aligns with legend left")
  AssertEq(btW, 256, "Bluetooth row shares legend width")
  AssertTrue(btY+btH <= legendY-3, "Bluetooth row leaves a gap above legend")
  AssertEq(DllCall("GetWindowLong", "Ptr", BluetoothStatusHandle, "Int", -16) & 15, 11, "Bluetooth button uses native owner drawing")
  for i, mode in [1,2] {
    SetDashboardTheme(mode)
    Loop, 4 {
      SetDashboardPalette(A_Index)
      for j, level in [82,20,0,-1] {
        BluetoothDevices := [{id:"demo",name:"A very long Bluetooth keyboard name & Unicode 键盘",battery:level,readAt:A_Now}]
        UpdateBluetoothStatus()
        model := BluetoothStatusModel()
        AssertEq(model.battery, level, "Display keeps 0%, low and unknown distinct")
        AssertTrue(InStr(model.detail,"Unicode 键盘"), "Tooltip retains complete device name")
        AssertEq(TileBrushes[BluetoothStatusHandle].bg, GetDashboardTheme().surface, "Bluetooth status has no separate background")
        DllCall("RedrawWindow", "Ptr", BluetoothStatusHandle, "Ptr", 0, "Ptr", 0, "UInt", 0x105)
      }
    }
  }
  BluetoothDevices := [], BluetoothError := false
  UpdateBluetoothStatus()
  AssertEq(BluetoothStatusModel().value, "", "Disconnected state clears stale percentage")
  AssertTrue(!BluetoothStatusModel().connected, "Disconnected state clears selected keyboard")
  BluetoothError := true
  AssertEq(BluetoothStatusModel().name, Tr("蓝牙状态不可用", "Bluetooth unavailable"), "Query error is distinguished from no keyboard")
  BluetoothDevices := savedDevices, BluetoothError := savedError
  UpdateBluetoothStatus()
  AssertEq(TileRenderErrors, 0, "Bluetooth status renders all themes and battery states")
}
