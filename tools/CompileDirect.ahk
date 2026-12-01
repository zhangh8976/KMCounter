#NoEnv
#NoTrayIcon
#SingleInstance Off
SetBatchLines, -1
; Use the official compiler's existing RunCMD path for /iLib. On this host,
; the cmd.exe wrapper produces a 4099-byte include list instead of a 3-byte
; UTF-8 BOM and appends invalid text to the EXE. Direct child creation works.
; Extract only from the bundled compiler; never alter its vendor binary.
compiler := A_ScriptDir "\AutoHotkey\Compiler\Ahk2Exe.exe"
generated := A_ScriptDir "\AutoHotkey\Compiler\DirectCompiler.ahk"
runtime := A_ScriptDir "\AutoHotkey\AutoHotkeyU32.exe"
module := DllCall("LoadLibraryEx", "Str", compiler, "Ptr", 0, "UInt", 2, "Ptr")
resource := DllCall("FindResource", "Ptr", module, "Ptr", 1, "Ptr", 10, "Ptr")
if (!module || !resource) {
  FileAppend, Cannot read the bundled Ahk2Exe script resource.`n, **
  ExitApp, 1
}
length := DllCall("SizeofResource", "Ptr", module, "Ptr", resource, "UInt")
data := DllCall("LoadResource", "Ptr", module, "Ptr", resource, "Ptr")
pointer := DllCall("LockResource", "Ptr", data, "Ptr")
source := StrGet(pointer, length, "UTF-8")
DllCall("FreeLibrary", "Ptr", module)
source := RegExReplace(source, "(?<=\n)if Store(?=\r?\n\{\s*tmpErrorData := RunCMD\(CmdLn, FirstScriptDir\))", "if true", changes)
if (changes != 1) {
  FileAppend, Unsupported compiler version: direct /iLib patch did not match exactly once.`n, **
  ExitApp, 1
}
file := FileOpen(generated, "w", "UTF-8")
if (!IsObject(file)) {
  FileAppend, Cannot write the generated compiler in the runtime folder.`n, **
  ExitApp, 1
}
file.Write(source), file.Close()
command := """" runtime """ /ErrorStdOut """ generated """"
for i, arg in A_Args
  command .= " """ arg """"
RunWait, %command%, , Hide UseErrorLevel
ExitApp, % ErrorLevel = "ERROR" ? 1 : ErrorLevel
