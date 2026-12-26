Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class NvmeProbe {
  [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)]
  static extern SafeFileHandle CreateFileW(string n, uint a, uint s, IntPtr sec, uint d, uint f, IntPtr t);
  [DllImport("kernel32.dll", SetLastError=true)]
  static extern bool DeviceIoControl(SafeFileHandle h, uint c, byte[] i, int il, byte[] o, int ol, out int r, IntPtr ov);
  static ulong U64(byte[] b, int o) { return BitConverter.ToUInt64(b, o); }
  public static string Query(int disk, int propId, uint sub) {
    SafeFileHandle h = CreateFileW("\\\\.\\PhysicalDrive" + disk, 0xC0000000u, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    if (h.IsInvalid) return "PhysicalDrive" + disk + ": open failed win32=" + Marshal.GetLastWin32Error();
    using (h) {
      byte[] buf = new byte[8 + 40 + 512];
      BitConverter.GetBytes(propId).CopyTo(buf, 0);
      BitConverter.GetBytes(0).CopyTo(buf, 4);
      BitConverter.GetBytes(3).CopyTo(buf, 8);
      BitConverter.GetBytes(2).CopyTo(buf, 12);
      BitConverter.GetBytes(2).CopyTo(buf, 16);
      BitConverter.GetBytes(sub).CopyTo(buf, 20);
      BitConverter.GetBytes(40).CopyTo(buf, 24);
      BitConverter.GetBytes(512).CopyTo(buf, 28);
      int ret;
      if (!DeviceIoControl(h, 0x2D1400u, buf, buf.Length, buf, buf.Length, out ret, IntPtr.Zero))
        return "PhysicalDrive" + disk + " prop=" + propId + " sub=" + sub + ": ioctl failed win32=" + Marshal.GetLastWin32Error();
      int off = 8 + BitConverter.ToInt32(buf, 24);
      if (off + 512 > buf.Length) return "PhysicalDrive" + disk + ": short reply";
      return String.Format("PhysicalDrive{0} prop={1}: CritWarn={2} TempC={3} Spare%={4} SpareThr%={5} Used%={6} ReadTB={7:F2} WrittenTB={8:F2} HostRdCmd={9} HostWrCmd={10} BusyMin={11} PowerCycles={12} PowerOnHours={13} UnsafeShutdowns={14} MediaErrors={15} ErrLogEntries={16}",
        disk, propId, buf[off], BitConverter.ToUInt16(buf, off+1) - 273, buf[off+3], buf[off+4], buf[off+5],
        U64(buf, off+32) * 512000.0 / 1e12, U64(buf, off+48) * 512000.0 / 1e12, U64(buf, off+64), U64(buf, off+80), U64(buf, off+96), U64(buf, off+112), U64(buf, off+128), U64(buf, off+144), U64(buf, off+160), U64(buf, off+176));
    }
  }
}
'@
foreach ($d in 0..3) { foreach ($p in 50,49) { [NvmeProbe]::Query($d,$p,0) } }
