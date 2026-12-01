; Read Windows' cached Bluetooth reports, never probe/maintain a radio connection.
; cfgmgr32 keeps this dependency-free in the compiled EXE. Only keyboard-class
; devnodes are followed to their Bluetooth parent; names are not used as filters.
InitBluetoothKeyboard() {
  global BluetoothDevices, BluetoothPreferred, BluetoothError, DemoMode
  BluetoothDevices := [], BluetoothError := false
  BluetoothPreferred := DemoMode ? "demo" : IniRead("KMCounter.ini", "bluetooth", "keyboard", "")
  if (DemoMode)
    BluetoothDevices := [{id:"demo", name:"MX Keys Mini", battery:82, readAt:A_Now, readTick:0}]
}

StartBluetoothKeyboard() {
  global DemoMode
  if (DemoMode)
    return
  ; Defer the first local scan until the main window and input hooks are ready.
  SetTimer, BluetoothChangeRefresh, -100
  ; This checks only local connection flags; battery reads remain hourly.
  SetTimer, RefreshBluetoothKeyboard, 60000
  OnMessage(0x219, "BluetoothDeviceChange")
  OnMessage(0x218, "BluetoothPowerChange")
}

BluetoothDeviceChange(wParam, lParam, message, handle) {
  if (wParam = 7 || wParam = 0x8000 || wParam = 0x8004) {
    SetTimer, BluetoothChangeRefresh, -1500
  }
}

BluetoothPowerChange(wParam, lParam, message, handle) {
  if (wParam = 7 || wParam = 18)
    BluetoothDeviceChange(7, 0, 0, 0)
}

BluetoothChangeRefresh() {
  RefreshBluetoothKeyboard()
}

RefreshBluetoothKeyboard() {
  global BluetoothDevices, BluetoothError, DemoMode
  if (DemoMode)
    return
  ; All calls below read the local device tree, not the remote GATT service.
  result := ReadBluetoothKeyboards(BluetoothDevices)
  BluetoothDevices := result.devices, BluetoothError := !result.ok
  UpdateBluetoothStatus()
}

ReadBluetoothKeyboards(previous := "", trace := false) {
  ; DEVINST handles belong to cfgmgr32's live session. Keep the DLL loaded
  ; across DllCall calls instead of losing the node table between calls.
  static module := DllCall("LoadLibrary", "Str", "cfgmgr32.dll", "Ptr")
  prior := {}, found := {}, devices := [], now := DllCall("GetTickCount64", "UInt64")
  for i, item in previous
    prior[item.id] := item
  ; GUID_DEVCLASS_KEYBOARD, CM_GETIDLIST_FILTER_CLASS | PRESENT.
  ids := BluetoothDeviceIds("{4D36E96B-E325-11CE-BFC1-08002BE10318}", 0x300, ok)
  if (trace)
    FileAppend, % "Keyboard interfaces: " ids.Length() "`n", *
  if (!ok)
    return {ok:false, devices:devices}
  for i, id in ids {
    locateStatus := DllCall("cfgmgr32\CM_Locate_DevNodeW", "UInt*", node, "WStr", id, "UInt", 0)
    if (trace)
      FileAppend, % "Locate " id " result=" locateStatus " node=" node "`n", *
    if (locateStatus)
      continue
    Loop, 10 {
      VarSetCapacity(instance, 1024, 0)
      idStatus := DllCall("cfgmgr32\CM_Get_Device_IDW", "UInt", node, "Ptr", &instance, "UInt", 512, "UInt", 0)
      if (trace && idStatus)
        FileAppend, % "Get ID result=" idStatus "`n", *
      if (idStatus)
        break
      path := StrGet(&instance, "UTF-16")
      if (trace)
        FileAppend, % "  " path "`n", *
      if (RegExMatch(path, "i)^BTH(?:LE|ENUM)\\DEV_([0-9A-F]{12})\\", match)) {
        StringUpper, address, match1
        if (trace)
          FileAppend, % "  Bluetooth flags=" BluetoothProperty(node, "{2BD67D8B-8BEB-48D5-87E0-6CDA3428040A}", 3) " connected=" BluetoothNodeConnected(node) "`n", *
        if (!found.HasKey(address) && BluetoothNodeConnected(node)) {
          name := BluetoothProperty(node, "{A45C254E-DF1C-4EFD-8020-67D146A850E0}", 14, "")
          if (name = "")
            name := BluetoothProperty(node, "{A45C254E-DF1C-4EFD-8020-67D146A850E0}", 2, "")
          old := prior[address]
          if (BluetoothBatteryDue(old, now)) {
            ; Windows Bluetooth battery percent, DEVPROP_TYPE_BYTE. Some
            ; drivers expose UINT32 instead. Missing/invalid is not zero.
            battery := NormalizeBluetoothBattery(BluetoothProperty(node, "{104EA319-6EE2-4701-BD47-8DDBF425BBE5}", 2, -1))
            readAt := A_Now, readTick := now
          } else
            battery := old.battery, readAt := old.readAt, readTick := old.readTick
          found[address] := {id:address, name:name, battery:battery, readAt:readAt, readTick:readTick}
        }
        break
      }
      if (DllCall("cfgmgr32\CM_Get_Parent", "UInt*", parent, "UInt", node, "UInt", 0))
        break
      node := parent
    }
  }
  ; Stable ordering when Windows returns HID collections in a different order.
  for id, item in found
    devices.Push(item)
  return {ok:true, devices:devices}
}

BluetoothDeviceIds(filter, flags, ByRef ok) {
  ok := false, result := []
  ; Retry only the documented size-change race during hotplug.
  Loop, 3 {
    if (DllCall("cfgmgr32\CM_Get_Device_ID_List_SizeW", "UInt*", count, "WStr", filter, "UInt", flags))
      return result
    VarSetCapacity(buffer, count*2, 0)
    status := DllCall("cfgmgr32\CM_Get_Device_ID_ListW", "WStr", filter, "Ptr", &buffer, "UInt", count, "UInt", flags)
    if (status = 0x1A)
      continue
    if (status)
      return result
    offset := 0
    while (offset < count-1) {
      value := StrGet(&buffer+offset*2, "UTF-16")
      if (value = "")
        break
      result.Push(value), offset += StrLen(value)+1
    }
    ok := true
    return result
  }
  return result
}

BluetoothProperty(node, guid, pid, fallback := -1) {
  VarSetCapacity(key, 20, 0)
  DllCall("ole32\CLSIDFromString", "WStr", guid, "Ptr", &key)
  NumPut(pid, key, 16, "UInt")
  size := 2048, type := 0
  VarSetCapacity(buffer, size, 0)
  if (DllCall("cfgmgr32\CM_Get_DevNode_PropertyW", "UInt", node, "Ptr", &key, "UInt*", type, "Ptr", &buffer, "UInt*", size, "UInt", 0))
    return fallback
  if (type = 3 && size = 1)
    return NumGet(buffer, 0, "UChar")
  if (type = 7 && size = 4)
    return NumGet(buffer, 0, "UInt")
  if (type = 18 && size >= 2 && size <= 2048)
    return StrGet(&buffer, size//2-1, "UTF-16")
  return fallback
}

BluetoothNodeConnected(node) {
  flags := BluetoothProperty(node, "{2BD67D8B-8BEB-48D5-87E0-6CDA3428040A}", 3)
  if (DllCall("cfgmgr32\CM_Get_DevNode_Status", "UInt*", status, "UInt*", problem, "UInt", node, "UInt", 0))
    return false
  return BluetoothConnected(flags, status)
}

BluetoothConnected(flags, status) {
  ; bthdef.h: BDIF_CONNECTED=0x20, BDIF_LE_CONNECTED=0x01000000.
  ; A paired, present devnode alone does NOT prove a live connection.
  if (status & 0x02000000 || !(status & 8) || status & 0x400)
    return false
  return flags >= 0 && (flags & 0x01000020) != 0
}

NormalizeBluetoothBattery(value) {
  return RegExMatch(value, "^\d{1,3}$") && value <= 100 ? value+0 : -1
}

BluetoothBatteryDue(previous, now) {
  return !IsObject(previous) || now-previous.readTick >= 3600000 || now < previous.readTick
}

SelectedBluetoothKeyboard(devices, preferred) {
  for i, item in devices
    if (item.id = preferred)
      return item
  return devices.Length() ? devices[1] : ""
}

BluetoothStatusModel() {
  global BluetoothDevices, BluetoothPreferred, BluetoothError
  device := SelectedBluetoothKeyboard(BluetoothDevices, BluetoothPreferred)
  if (!IsObject(device))
    return {name:BluetoothError ? Tr("蓝牙状态不可用", "Bluetooth unavailable") : Tr("未连接蓝牙键盘", "No Bluetooth keyboard"), value:"", battery:-1, detail:Tr("仅显示当前连接的蓝牙键盘", "Only connected Bluetooth keyboards are shown")}
  name := device.name != "" ? device.name : Tr("蓝牙键盘", "Bluetooth keyboard")
  value := device.battery >= 0 ? device.battery "%" : Tr("电量未知", "Unknown")
  FormatTime, checked, % device.readAt, HH:mm
  detail := name " · " value "`n" Tr("蓝牙上报电量 · 每小时读取", "Bluetooth-reported battery · Read hourly") "`n" Tr("上次读取：", "Last read: ") checked
  if (BluetoothDevices.Length() > 1)
    detail .= "`n" Tr("点击选择键盘", "Click to choose a keyboard")
  return {name:name, value:value, battery:device.battery, detail:detail, connected:true}
}

UpdateBluetoothStatus() {
  global BluetoothStatusHandle, BluetoothDetailText
  if (!BluetoothStatusHandle)
    return
  model := BluetoothStatusModel(), theme := GetDashboardTheme()
  BluetoothDetailText := model.detail
  GuiControl, 1:, BluetoothStatus, % model.name (model.value != "" ? " · " model.value : "")
  PaintTile(BluetoothStatusHandle, theme.surface, theme.muted, true, "bluetooth")
  DllCall("InvalidateRect", "Ptr", BluetoothStatusHandle, "Ptr", 0, "Int", 0)
}

ShowBluetoothKeyboardMenu() {
  global BluetoothDevices, BluetoothPreferred, BluetoothMenuDevices
  if (BluetoothDevices.Length() < 2)
    return
  BluetoothMenuDevices := BluetoothDevices.Clone()
  Menu, BluetoothKeyboardMenu, Add
  Menu, BluetoothKeyboardMenu, DeleteAll
  selected := SelectedBluetoothKeyboard(BluetoothDevices, BluetoothPreferred)
  for i, device in BluetoothMenuDevices {
    label := i ". " StrReplace(device.name, "&", "&&") " · " (device.battery >= 0 ? device.battery "%" : Tr("电量未知", "Unknown"))
    Menu, BluetoothKeyboardMenu, Add, %label%, SelectBluetoothKeyboard
    if (device.id = selected.id)
      Menu, BluetoothKeyboardMenu, Check, %label%
  }
  Menu, BluetoothKeyboardMenu, Show
}

SelectBluetoothKeyboard(itemName, itemPos, menuName) {
  global BluetoothMenuDevices, BluetoothPreferred, DemoMode
  BluetoothPreferred := BluetoothMenuDevices[itemPos].id
  UpdateBluetoothStatus()
  if (!DemoMode)
    SaveData()
}

DrawBluetoothStatus(hdc, graphics, width, height, font) {
  global ThemeIndex
  theme := GetDashboardTheme(), model := BluetoothStatusModel()
  color := theme.muted
  DllCall("gdiplus\GdipCreatePen1", "UInt", "0xFF" color, "Float", 1.2, "Int", 2, "Ptr*", pen)
  ; Compact Bluetooth rune, no font-glyph dependency.
  for i, line in [[8,3,8,19],[8,3,13,7],[13,7,3,15],[3,7,13,15],[13,15,8,19]]
    DllCall("gdiplus\GdipDrawLine", "Ptr", graphics, "Ptr", pen, "Float", line[1], "Float", line[2], "Float", line[3], "Float", line[4])
  DllCall("gdiplus\GdipDeletePen", "Ptr", pen)
  DllCall("SelectObject", "Ptr", hdc, "Ptr", font)
  DllCall("SetBkMode", "Ptr", hdc, "Int", 1)
  valueWidth := model.value != "" ? MeasureStatTextForDC(hdc, model.value)+2 : 0
  nameRight := width-(valueWidth ? valueWidth+10 : 0)-(model.battery >= 0 ? 27 : 0)
  DrawBluetoothText(hdc, model.name, 22, nameRight, height, model.connected ? theme.text : theme.muted)
  if (model.value != "") {
    batteryColor := model.battery >= 0 && model.battery <= 20 ? (ThemeIndex=1 ? "E4B77B" : "97600C") : theme.muted
    DrawBluetoothText(hdc, model.value, width-valueWidth, width, height, batteryColor)
    if (model.battery >= 0) {
      x := width-valueWidth-27, y := (height-9)/2
      DllCall("gdiplus\GdipCreatePen1", "UInt", "0xFF" batteryColor, "Float", 1, "Int", 2, "Ptr*", pen)
      DllCall("gdiplus\GdipCreateSolidFill", "UInt", "0xFF" batteryColor, "Ptr*", fill)
      path := KeycapPath(x, y, 19, 9, 2)
      DllCall("gdiplus\GdipDrawPath", "Ptr", graphics, "Ptr", pen, "Ptr", path)
      DllCall("gdiplus\GdipFillRectangle", "Ptr", graphics, "Ptr", fill, "Float", x+20, "Float", y+3, "Float", 1.5, "Float", 3)
      if (model.battery > 0)
        DllCall("gdiplus\GdipFillRectangle", "Ptr", graphics, "Ptr", fill, "Float", x+2, "Float", y+2, "Float", 15*model.battery/100, "Float", 5)
      DllCall("gdiplus\GdipDeletePath", "Ptr", path)
      DllCall("gdiplus\GdipDeleteBrush", "Ptr", fill)
      DllCall("gdiplus\GdipDeletePen", "Ptr", pen)
    }
  }
}

MeasureStatTextForDC(dc, text) {
  VarSetCapacity(size, 8, 0)
  DllCall("gdi32\GetTextExtentPoint32W", "Ptr", dc, "WStr", text, "Int", StrLen(text), "Ptr", &size)
  return NumGet(size, 0, "Int")
}

DrawBluetoothText(dc, text, left, right, height, color) {
  VarSetCapacity(rect, 16, 0)
  NumPut(left, rect, 0, "Int"), NumPut(right, rect, 8, "Int"), NumPut(height, rect, 12, "Int")
  DllCall("SetTextColor", "Ptr", dc, "UInt", RGBtoBGR(color))
  DllCall("DrawTextW", "Ptr", dc, "WStr", text, "Int", -1, "Ptr", &rect, "UInt", 0x8824)
}
