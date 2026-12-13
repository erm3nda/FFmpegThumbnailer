On Error Resume Next
Dim o
Set o = CreateObject("FFmpegThumbnailer.FFmpegThumbnailProvider")
If Err.Number <> 0 Then
  WScript.Echo "FALLO ProgID: 0x" & Hex(Err.Number) & " " & Err.Description
  Err.Clear
  Dim o2
  Set o2 = CreateObject("CLSID:BA7D6D24-8022-406D-847C-141FC47427BD")
  If Err.Number <> 0 Then
    WScript.Echo "FALLO CLSID: 0x" & Hex(Err.Number) & " " & Err.Description
  Else
    WScript.Echo "OK por CLSID"
  End If
Else
  WScript.Echo "OK por ProgID: " & TypeName(o)
End If
