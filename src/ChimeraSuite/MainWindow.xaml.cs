using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Management;
using System.Net.Http;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Media;
using Microsoft.Win32;

namespace ChimeraSuite
{
    public class HaloEdition
    {
        public string Type { get; set; }
        public string Name { get; set; }
        public string ExePath { get; set; }
        public string Version { get; set; }
        public bool Is110 { get; set; }
        public bool IsTrial { get; set; }
        public bool LAA { get; set; }
    }

    public class ChimeraState
    {
        public bool Installed { get; set; }
        public string Version { get; set; }
        public List<string> MissingFiles { get; set; } = new List<string>();
    }

    public partial class MainWindow : Window
    {
        private readonly string _baseDir;
        private string _haloDir;
        private string _lang = "es";
        private List<HaloEdition> _editions = new List<HaloEdition>();
        private List<string> _foundHaloDirs = new List<string>();
        private int _foundHaloIdx = 0;
        private Dictionary<string, object> _lastRelease;
        private static readonly Encoding Utf8NoBom = new UTF8Encoding(false);
        private static readonly HttpClient Http = CreateHttpClient();

        private static HttpClient CreateHttpClient()
        {
            var c = new HttpClient { Timeout = TimeSpan.FromSeconds(120) };
            c.DefaultRequestHeaders.UserAgent.ParseAdd("ChimeraDeploymentSuite/6.0");
            c.DefaultRequestHeaders.Accept.ParseAdd("application/vnd.github+json");
            return c;
        }

        public MainWindow()
        {
            InitializeComponent();
            _baseDir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\');
            _haloDir = _baseDir;

            WireEvents();
            InitStartupState();
        }

        private string T(string key)
        {
            if (Localization.Strings.TryGetValue(_lang, out var dict) && dict.TryGetValue(key, out var val))
                return val;
            return key;
        }

        private void InitStartupState()
        {
            string bundledDir = Path.Combine(_baseDir, "chimera_files");
            if (File.Exists(Path.Combine(bundledDir, "strings.dll")))
            {
                TxtLocalPath.Text = bundledDir;
                RbLocal.IsChecked = true;
            }
            else
            {
                RbCloud.IsChecked = true;
            }

            if (DetectHalo(_haloDir).Count == 0)
            {
                var found = FindHaloInstallations();
                if (found.Count > 0)
                {
                    _haloDir = found[0];
                    _foundHaloIdx = 0;
                }
            }
        }

        private void WireEvents()
        {
            TitleBar.MouseLeftButtonDown += (s, e) => { try { DragMove(); } catch { } };
            BtnMin.Click += (s, e) => WindowState = WindowState.Minimized;
            BtnClose.Click += (s, e) => Close();
            BtnSplashClose.Click += (s, e) => Close();
            BtnGithub.Click += (s, e) => OpenUrl("https://github.com/SnowyMouse/chimera");

            BtnLangEs.Click += (s, e) => EnterMainUi("es");
            BtnLangEn.Click += (s, e) => EnterMainUi("en");
            BtnSwitchLang.Click += (s, e) =>
            {
                ApplyUiLanguage(_lang == "es" ? "en" : "es");
                LogInfo(T("ReadyLog"));
            };

            BtnTabDeploy.Click += (s, e) => SelectTab("Deploy");
            BtnTabConfig.Click += (s, e) => { LoadIniToUi(); SelectTab("Config"); };
            BtnTabCmds.Click += (s, e) => { LoadCommandsFromInit(); SelectTab("Cmds"); };
            BtnTabTools.Click += (s, e) => SelectTab("Tools");

            BtnAutoFind.Click += (s, e) =>
            {
                var found = FindHaloInstallations();
                if (found.Count == 0) LogWarn(T("AutoNotFoundLog"));
                else if (found.Count == 1)
                {
                    _haloDir = found[0];
                    RefreshStatus();
                    LogOk(string.Format(T("AutoFoundLog"), _haloDir));
                }
                else
                {
                    _foundHaloIdx = (_foundHaloIdx + 1) % found.Count;
                    _haloDir = found[_foundHaloIdx];
                    RefreshStatus();
                    LogOk(string.Format(T("AutoFoundMulti"), found.Count, _haloDir));
                }
            };

            BtnBrowseHalo.Click += (s, e) =>
            {
                using (var fbd = new System.Windows.Forms.FolderBrowserDialog { SelectedPath = _haloDir })
                {
                    if (fbd.ShowDialog() == System.Windows.Forms.DialogResult.OK)
                    {
                        _haloDir = fbd.SelectedPath.TrimEnd('\\');
                        RefreshStatus();
                    }
                }
            };

            BtnPickFolder.Click += (s, e) =>
            {
                using (var fbd = new System.Windows.Forms.FolderBrowserDialog())
                {
                    if (fbd.ShowDialog() == System.Windows.Forms.DialogResult.OK)
                    {
                        TxtLocalPath.Text = fbd.SelectedPath;
                        RbLocal.IsChecked = true;
                    }
                }
            };

            BtnPickFile.Click += (s, e) =>
            {
                var ofd = new OpenFileDialog { Filter = "Archives (*.7z;*.zip)|*.7z;*.zip|All (*.*)|*.*" };
                if (ofd.ShowDialog() == true)
                {
                    TxtLocalPath.Text = ofd.FileName;
                    RbLocal.IsChecked = true;
                }
            };

            BtnInstall.Click += async (s, e) => await RunInstallAsync();
            BtnCheckUpd.Click += async (s, e) => await RunCheckUpdatesAsync();
            BtnChangelog.Click += async (s, e) => await RunShowChangelogAsync();
            BtnUninstall.Click += (s, e) => RunUninstall();

            BtnAutoMon.Click += (s, e) => DetectMonitor();
            BtnSaveIni.Click += (s, e) =>
            {
                if (SaveUiSettingsToIni()) { LogOk(T("SavingExit")); SetProgress(100); }
                else LogErr("chimera.ini not found.");
            };
            BtnOpenIni.Click += (s, e) =>
            {
                string p = Path.Combine(_haloDir, "chimera.ini");
                if (File.Exists(p)) Process.Start("notepad.exe", $"\"{p}\"");
                else LogErr("chimera.ini not found.");
            };
            BtnResetIni.Click += (s, e) =>
            {
                string src = Path.Combine(_baseDir, "chimera_files", "chimera.ini");
                if (!File.Exists(src)) src = Path.Combine(_haloDir, "chimera.ini.new");
                if (File.Exists(src))
                {
                    File.Copy(src, Path.Combine(_haloDir, "chimera.ini"), true);
                    SaveUiSettingsToIni();
                    LoadIniToUi();
                    LogOk(_lang == "es" ? "chimera.ini restaurado y calibrado." : "chimera.ini restored and calibrated.");
                }
                else LogWarn(_lang == "es" ? "No se encontró plantilla chimera.ini original." : "Original chimera.ini template not found.");
            };

            BtnPresetNoBs.Click += (s, e) =>
            {
                ChkCmdNoMouseAcc.IsChecked = true;
                ChkCmdNoLoadScr.IsChecked = true;
                ChkCmdNoHoldF1.IsChecked = true;
                ChkCmdNoGtInd.IsChecked = true;
                ChkCmdNoGtRules.IsChecked = true;
                LogOk(_lang == "es" ? "Preset \"Sin Molestias\" (chimera_block_all_bullshit) marcado. Pulsa Guardar comandos." : "\"Block All Bullshit\" preset checked. Click Save commands.");
            };
            BtnSaveCmds.Click += (s, e) =>
            {
                try
                {
                    SaveCommandsToInit();
                    string iniPath = Path.Combine(_haloDir, "chimera.ini");
                    if (File.Exists(iniPath))
                    {
                        string c = File.ReadAllText(iniPath, Encoding.UTF8);
                        c = SetIniKeyInSection(c, "halo", "exec", "chimera_init.txt");
                        File.WriteAllText(iniPath, c, Utf8NoBom);
                    }
                    LogOk(_lang == "es" ? "Comandos guardados en chimera_init.txt." : "Commands saved to chimera_init.txt.");
                    SetProgress(100);
                }
                catch (Exception ex) { LogErr(ex.Message); }
            };
            BtnOpenInit.Click += (s, e) =>
            {
                string p = Path.Combine(_haloDir, "chimera_init.txt");
                if (!File.Exists(p)) SaveCommandsToInit();
                Process.Start("notepad.exe", $"\"{p}\"");
            };

            BtnScan.Click += (s, e) =>
            {
                SetBusy(true); SetProgress(30);
                try { RefreshStatus(); RunHaloIntegrityCheck(); SetProgress(100); }
                finally { SetBusy(false); }
            };
            BtnBackupIni.Click += (s, e) =>
            {
                string p = Path.Combine(_haloDir, "chimera.ini");
                if (File.Exists(p))
                {
                    string dst = Path.Combine(_haloDir, "chimera_backup_" + DateTime.Now.ToString("yyyyMMdd_HHmmss") + ".ini");
                    File.Copy(p, dst, true);
                    LogOk((_lang == "es" ? "Respaldo creado: " : "Backup created: ") + Path.GetFileName(dst));
                }
                else LogWarn("chimera.ini not found.");
            };
            BtnExportDiag.Click += (s, e) =>
            {
                var rep = RunHaloIntegrityCheck();
                string outPath = Path.Combine(_haloDir, "chimera_diagnostico_" + DateTime.Now.ToString("yyyyMMdd_HHmmss") + ".txt");
                File.WriteAllLines(outPath, rep, Utf8NoBom);
                LogOk((_lang == "es" ? "Reporte exportado: " : "Report exported: ") + Path.GetFileName(outPath));
            };

            BtnOpenHalo.Click += (s, e) => { if (Directory.Exists(_haloDir)) Process.Start("explorer.exe", $"\"{_haloDir}\""); };
            BtnOpenMods.Click += (s, e) => { string d = Path.Combine(_haloDir, "mods"); Directory.CreateDirectory(d); Process.Start("explorer.exe", $"\"{d}\""); };
            BtnOpenMaps.Click += (s, e) => { string d = Path.Combine(_haloDir, "maps"); if (Directory.Exists(d)) Process.Start("explorer.exe", $"\"{d}\""); };

            BtnPatchLaa.Click += (s, e) => RunPatchLaa();
            BtnCompressMap.Click += async (s, e) => await RunCompressMapAsync();
            BtnDx9Help.Click += (s, e) => OpenUrl("https://www.microsoft.com/en-us/download/details.aspx?id=35");

            BtnSaveExit.Click += (s, e) =>
            {
                try { SaveUiSettingsToIni(); } catch { }
                Close();
            };
            BtnSaveLaunch.Click += (s, e) =>
            {
                try { SaveUiSettingsToIni(); } catch { }
                string exe = _editions.Count > 0 ? _editions[0].ExePath :
                             File.Exists(Path.Combine(_haloDir, "haloce.exe")) ? Path.Combine(_haloDir, "haloce.exe") :
                             File.Exists(Path.Combine(_haloDir, "halo.exe")) ? Path.Combine(_haloDir, "halo.exe") : null;
                if (!string.IsNullOrEmpty(exe) && File.Exists(exe))
                {
                    Process.Start(new ProcessStartInfo { FileName = exe, WorkingDirectory = _haloDir, UseShellExecute = true });
                    Close();
                }
                else LogErr(T("HaloNotFound"));
            };
        }

        private void EnterMainUi(string langCode)
        {
            ApplyUiLanguage(langCode);
            SplashOverlay.Visibility = Visibility.Collapsed;
            SelectTab("Deploy");
            LogInfo(T("ReadyLog"));
            if (File.Exists(Path.Combine(_baseDir, "chimera_files", "strings.dll")))
                LogOk(T("OfflineReady"));
            if (!string.Equals(_haloDir, _baseDir, StringComparison.OrdinalIgnoreCase) && _editions.Count > 0)
            {
                if (_foundHaloDirs.Count > 1)
                    LogOk(string.Format(T("AutoFoundMulti"), _foundHaloDirs.Count, _haloDir));
                else
                    LogOk(string.Format(T("AutoFoundLog"), _haloDir));
            }
        }

        private void SelectTab(string tab)
        {
            PanelDeploy.Visibility = tab == "Deploy" ? Visibility.Visible : Visibility.Collapsed;
            PanelConfig.Visibility = tab == "Config" ? Visibility.Visible : Visibility.Collapsed;
            PanelCmds.Visibility = tab == "Cmds" ? Visibility.Visible : Visibility.Collapsed;
            PanelTools.Visibility = tab == "Tools" ? Visibility.Visible : Visibility.Collapsed;

            var active = BrushFromHex("#38BDF8");
            var muted = BrushFromHex("#94A3B8");
            BtnTabDeploy.Foreground = tab == "Deploy" ? active : muted;
            BtnTabConfig.Foreground = tab == "Config" ? active : muted;
            BtnTabCmds.Foreground = tab == "Cmds" ? active : muted;
            BtnTabTools.Foreground = tab == "Tools" ? active : muted;
        }

        private void ApplyTooltips(string langCode)
        {
            if (!Localization.Tips.TryGetValue(langCode, out var map)) return;
            foreach (var kv in map)
            {
                if (FindName(kv.Key) is FrameworkElement ctrl)
                {
                    ctrl.ToolTip = kv.Value;
                    ToolTipService.SetInitialShowDelay(ctrl, 250);
                    ToolTipService.SetShowDuration(ctrl, 15000);
                    ToolTipService.SetBetweenShowDelay(ctrl, 100);
                }
            }
        }

        private void ApplyUiLanguage(string langCode)
        {
            _lang = langCode == "en" ? "en" : "es";
            TxtMotto.Text = T("Motto");
            TxtCredits.Text = T("Credits");
            BtnSwitchLang.Content = _lang == "es" ? "ES ⇄ EN" : "EN ⇄ ES";

            BtnTabDeploy.Content = T("TabDeploy");
            BtnTabConfig.Content = T("TabConfig");
            BtnTabCmds.Content = T("TabCmds");
            BtnTabTools.Content = T("TabTools");

            LblSecHalo.Text = T("SecHalo");
            BtnAutoFind.Content = T("BtnAutoFind");
            BtnBrowseHalo.Content = T("BtnChangeDir");
            LblSecSource.Text = T("SecSource");
            RbCloud.Content = T("RbCloud");
            RbLocal.Content = T("RbLocal");
            BtnPickFolder.Content = T("BtnFolder");
            BtnPickFile.Content = T("BtnArchive");
            ChkKeepIni.Content = T("ChkKeepIni");
            BtnInstall.Content = T("BtnInstall");
            BtnCheckUpd.Content = T("BtnCheckUpd");
            BtnChangelog.Content = T("BtnChangelog");
            BtnUninstall.Content = T("BtnUninstall");

            LblSecConfigFont.Text = T("SecConfigFont");
            TxtFontDesc.Text = T("LblFontDesc");
            LblSecConfigVideo.Text = T("SecConfigVideo");
            ChkConsole.Content = T("ChkConsole");
            ChkOptimal.Content = T("ChkOptimal");
            ChkBgPlay.Content = T("ChkBgPlay");
            ChkSkipIntro.Content = T("ChkSkipIntro");
            ChkAutoQuery.Content = T("ChkAutoQuery");
            ChkMapCompat.Content = T("ChkMapCompat");
            ChkMenuMusic.Content = T("ChkMenuMusic");
            ChkMultiInst.Content = T("ChkMultiInst");
            ChkVsync.Content = T("ChkVsync");
            ChkWindowed.Content = T("ChkWindowed");
            ChkBorderless.Content = T("ChkBorderless");
            ChkLua.Content = T("ChkLua");
            ChkRamBuf.Content = T("ChkRamBuf");
            ChkMemBench.Content = T("ChkMemBench");
            ChkHotkeys.Content = T("ChkHotkeys");
            LblAf.Text = T("LblAf");
            LblMapSize.Text = T("LblMapSize");
            LblRes.Text = T("LblRes");
            BtnAutoMon.Content = T("BtnAutoMon");
            BtnSaveIni.Content = T("BtnSaveIni");
            BtnOpenIni.Content = T("BtnOpenIni");
            BtnResetIni.Content = T("BtnResetIni");

            LblSecCmdVisual.Text = T("SecCmdVisual");
            LblSecCmdPlay.Text = T("SecCmdPlay");
            LblWidescreen.Text = T("LblWidescreen");
            LblFov.Text = T("LblFov");
            LblThrottle.Text = T("LblThrottle");
            BtnPresetNoBs.Content = T("BtnPresetNoBs");
            BtnSaveCmds.Content = T("BtnSaveCmds");
            BtnOpenInit.Content = T("BtnOpenInit");

            ChkCmdAf.Content = T("ChkCmdAf");
            ChkCmdUncapCin.Content = T("ChkCmdUncapCin");
            ChkCmdModelDet.Content = T("ChkCmdModelDet");
            ChkCmdLockFpFov.Content = T("ChkCmdLockFpFov");
            ChkCmdNoZoomBlur.Content = T("ChkCmdNoZoomBlur");
            ChkCmdNoLetterbox.Content = T("ChkCmdNoLetterbox");
            ChkCmdSplitHud.Content = T("ChkCmdSplitHud");
            ChkCmdShowFps.Content = T("ChkCmdShowFps");
            ChkCmdShowTimer.Content = T("ChkCmdShowTimer");
            ChkCmdShowCoords.Content = T("ChkCmdShowCoords");
            ChkCmdNoMouseAcc.Content = T("ChkCmdNoMouseAcc");
            ChkCmdAimAssist.Content = T("ChkCmdAimAssist");
            ChkCmdNoAutoCenter.Content = T("ChkCmdNoAutoCenter");
            ChkCmdAutoUncrouch.Content = T("ChkCmdAutoUncrouch");
            ChkCmdShrinkWeap.Content = T("ChkCmdShrinkWeap");
            ChkCmdSpamJoin.Content = T("ChkCmdSpamJoin");
            ChkCmdDevmode.Content = T("ChkCmdDevmode");
            ChkCmdAllPass.Content = T("ChkCmdAllPass");
            ChkCmdNoLoadScr.Content = T("ChkCmdNoLoadScr");
            ChkCmdNoHoldF1.Content = T("ChkCmdNoHoldF1");
            ChkCmdNoGtInd.Content = T("ChkCmdNoGtInd");
            ChkCmdNoGtRules.Content = T("ChkCmdNoGtRules");
            ChkCmdNoQuotes.Content = T("ChkCmdNoQuotes");
            ChkCmdStreamer.Content = T("ChkCmdStreamer");

            LblSecDiag.Text = T("SecDiag");
            BtnScan.Content = T("BtnScan");
            BtnBackupIni.Content = T("BtnBackupIni");
            BtnExportDiag.Content = T("BtnExportDiag");
            LblSecQuickDirs.Text = T("SecQuickDirs");
            BtnOpenHalo.Content = T("BtnOpenHalo");
            BtnOpenMods.Content = T("BtnOpenMods");
            BtnOpenMaps.Content = T("BtnOpenMaps");
            LblSecAdvTools.Text = T("SecAdvTools");
            BtnPatchLaa.Content = T("BtnPatchLaa");
            BtnCompressMap.Content = T("BtnCompressMap");
            BtnDx9Help.Content = T("BtnDx9Help");

            BtnSaveExit.Content = T("BtnSaveExit");
            BtnSaveLaunch.Content = T("BtnSaveLaunch");

            ApplyTooltips(_lang);
            RefreshStatus();
        }

        private static SolidColorBrush BrushFromHex(string hex) => (SolidColorBrush)new BrushConverter().ConvertFromString(hex);

        private void SetBadge(Border border, TextBlock txt, string text, string bg, string brd, string fg)
        {
            border.Background = BrushFromHex(bg);
            border.BorderBrush = BrushFromHex(brd);
            txt.Foreground = BrushFromHex(fg);
            txt.Text = text;
        }

        private void SetProgress(double val) => ProgBar.Value = Math.Max(0, Math.Min(100, val));

        private void SetBusy(bool busy)
        {
            BtnInstall.IsEnabled = !busy;
            BtnCheckUpd.IsEnabled = !busy;
            BtnChangelog.IsEnabled = !busy;
            BtnUninstall.IsEnabled = !busy;
            BtnScan.IsEnabled = !busy;
            BtnPatchLaa.IsEnabled = !busy;
            BtnCompressMap.IsEnabled = !busy;
            Cursor = busy ? System.Windows.Input.Cursors.Wait : System.Windows.Input.Cursors.Arrow;
        }

        private void WriteLog(string tag, string msg, string colorHex)
        {
            string ts = DateTime.Now.ToString("HH:mm:ss");
            var para = RtbLog.Document.Blocks.LastBlock as Paragraph;
            if (para == null)
            {
                para = new Paragraph { Margin = new Thickness(0, 1, 0, 1) };
                RtbLog.Document.Blocks.Add(para);
            }
            else if (para.Inlines.Count > 0)
            {
                para.Inlines.Add(new LineBreak());
            }
            para.Inlines.Add(new Run($"[{ts}] ") { Foreground = BrushFromHex("#64748B") });
            para.Inlines.Add(new Run($"[{tag}] ") { Foreground = BrushFromHex(colorHex), FontWeight = FontWeights.Bold });
            para.Inlines.Add(new Run(msg) { Foreground = BrushFromHex("#E2E8F0") });
            RtbLog.ScrollToEnd();
        }

        private void LogInfo(string m) => WriteLog("INFO", m, "#38BDF8");
        private void LogOk(string m) => WriteLog("OK", m, "#34D399");
        private void LogWarn(string m) => WriteLog("WARN", m, "#FBBF24");
        private void LogErr(string m) => WriteLog("ERR", m, "#F87171");

        private static bool TestExeLaa(string exePath)
        {
            try
            {
                using (var fs = File.OpenRead(exePath))
                using (var br = new BinaryReader(fs))
                {
                    fs.Seek(0x3C, SeekOrigin.Begin);
                    int peOff = br.ReadInt32();
                    fs.Seek(peOff + 22, SeekOrigin.Begin);
                    ushort chars = br.ReadUInt16();
                    return (chars & 0x0020) != 0;
                }
            }
            catch { return false; }
        }

        private static bool TestIsChimeraDll(string dllPath)
        {
            try
            {
                if (!File.Exists(dllPath)) return false;
                if (new FileInfo(dllPath).Length > 1000000) return true;
                string txt = Encoding.ASCII.GetString(File.ReadAllBytes(dllPath));
                return txt.IndexOf("chimera.ini", StringComparison.OrdinalIgnoreCase) >= 0;
            }
            catch { return false; }
        }

        private List<HaloEdition> DetectHalo(string dir)
        {
            var list = new List<HaloEdition>();
            if (string.IsNullOrEmpty(dir) || !Directory.Exists(dir)) return list;

            var defs = new[]
            {
                new { File = "halo.exe", Type = "PC", Name = "Halo: Combat Evolved (PC / Retail)", Trial = false },
                new { File = "haloce.exe", Type = "CE", Name = "Halo: Custom Edition", Trial = false },
                new { File = "halotrial.exe", Type = "TRIAL", Name = "Halo: Combat Evolved (Trial)", Trial = true },
            };

            foreach (var d in defs)
            {
                string p = Path.Combine(dir, d.File);
                if (!File.Exists(p)) continue;
                var vi = FileVersionInfo.GetVersionInfo(p);
                string ver = !string.IsNullOrWhiteSpace(vi.FileVersion) ? vi.FileVersion.Trim() : "Unknown";
                bool is110 = ver.StartsWith("01.00.10") || ver.StartsWith("1.0.10") || ver.StartsWith("1.00.10");
                list.Add(new HaloEdition
                {
                    Type = d.Type, Name = d.Name, ExePath = p, Version = ver,
                    Is110 = is110, IsTrial = d.Trial, LAA = TestExeLaa(p)
                });
            }
            return list;
        }

        private List<string> FindHaloInstallations()
        {
            var found = new List<string>();
            var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

            void TryAdd(string d)
            {
                if (string.IsNullOrWhiteSpace(d)) return;
                d = d.Trim().Trim('"').TrimEnd('\\');
                if (!Directory.Exists(d)) return;
                if (File.Exists(Path.Combine(d, "halo.exe")) || File.Exists(Path.Combine(d, "haloce.exe")) || File.Exists(Path.Combine(d, "halotrial.exe")))
                {
                    if (seen.Add(d)) found.Add(d);
                }
            }

            TryAdd(_baseDir);

            // Registry keys
            string[] regPaths =
            {
                @"SOFTWARE\Microsoft\Microsoft Games\Halo",
                @"SOFTWARE\WOW6432Node\Microsoft\Microsoft Games\Halo",
                @"SOFTWARE\Microsoft\Microsoft Games\Halo CE",
                @"SOFTWARE\WOW6432Node\Microsoft\Microsoft Games\Halo CE",
                @"SOFTWARE\Microsoft\Microsoft Games\Halo Trial",
                @"SOFTWARE\WOW6432Node\Microsoft\Microsoft Games\Halo Trial"
            };
            foreach (var rp in regPaths)
            {
                try
                {
                    using (var key = Registry.LocalMachine.OpenSubKey(rp))
                    {
                        if (key == null) continue;
                        foreach (var name in new[] { "EXE Path", "InstallDir", "InstallLocation", "Path" })
                            TryAdd(key.GetValue(name) as string);
                    }
                }
                catch { }
            }

            // Uninstall keys
            foreach (var root in new[] { Registry.LocalMachine, Registry.CurrentUser })
            {
                foreach (var sub in new[] { @"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall", @"SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall" })
                {
                    try
                    {
                        using (var uk = root.OpenSubKey(sub))
                        {
                            if (uk == null) continue;
                            foreach (var skName in uk.GetSubKeyNames())
                            {
                                using (var sk = uk.OpenSubKey(skName))
                                {
                                    string dn = sk?.GetValue("DisplayName") as string;
                                    if (dn == null || dn.IndexOf("Halo", StringComparison.OrdinalIgnoreCase) < 0) continue;
                                    TryAdd(sk.GetValue("InstallLocation") as string);
                                    string icon = sk.GetValue("DisplayIcon") as string;
                                    if (!string.IsNullOrEmpty(icon))
                                    {
                                        string p = icon.Split(',')[0].Trim('"');
                                        if (!string.IsNullOrEmpty(p)) TryAdd(Path.GetDirectoryName(p));
                                    }
                                }
                            }
                        }
                    }
                    catch { }
                }
            }

            // Shortcuts (.lnk) on Desktop & Start Menu
            try
            {
                Type shellType = Type.GetTypeFromProgID("WScript.Shell");
                if (shellType != null)
                {
                    dynamic wsh = Activator.CreateInstance(shellType);
                    string[] lnkDirs =
                    {
                        Environment.GetFolderPath(Environment.SpecialFolder.Desktop),
                        Environment.GetFolderPath(Environment.SpecialFolder.CommonDesktopDirectory),
                        Environment.GetFolderPath(Environment.SpecialFolder.Programs),
                        Environment.GetFolderPath(Environment.SpecialFolder.CommonPrograms)
                    };
                    foreach (var ld in lnkDirs.Where(d => !string.IsNullOrEmpty(d) && Directory.Exists(d)))
                    {
                        foreach (var lnk in Directory.EnumerateFiles(ld, "*halo*.lnk", SearchOption.AllDirectories))
                        {
                            try
                            {
                                dynamic sc = wsh.CreateShortcut(lnk);
                                string tp = sc.TargetPath as string;
                                if (!string.IsNullOrEmpty(tp)) TryAdd(Path.GetDirectoryName(tp));
                            }
                            catch { }
                        }
                    }
                }
            }
            catch { }

            // Common paths on all fixed drives
            string[] relPaths =
            {
                @"Program Files (x86)\Microsoft Games\Halo",
                @"Program Files (x86)\Microsoft Games\Halo Combat Evolved",
                @"Program Files (x86)\Microsoft Games\Halo Custom Edition",
                @"Program Files (x86)\Microsoft Games\Halo Trial",
                @"Program Files\Microsoft Games\Halo",
                @"Program Files\Microsoft Games\Halo Combat Evolved",
                @"Program Files\Microsoft Games\Halo Custom Edition",
                @"Games\Halo", @"Games\Halo Combat Evolved", @"Games\Halo Custom Edition", @"Games\Halo CE",
                @"Juegos\Halo", @"Juegos\Halo Combat Evolved", @"Juegos\Halo Custom Edition", @"Juegos\Halo CE",
                @"Halo", @"Halo Combat Evolved", @"Halo Custom Edition", @"Halo CE"
            };
            try
            {
                foreach (var dr in DriveInfo.GetDrives().Where(d => d.DriveType == DriveType.Fixed && d.IsReady))
                    foreach (var rp in relPaths)
                        TryAdd(Path.Combine(dr.RootDirectory.FullName, rp));
            }
            catch { }

            // User folders
            string[] userDirs =
            {
                Environment.GetFolderPath(Environment.SpecialFolder.Desktop),
                Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments),
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Downloads")
            };
            foreach (var ud in userDirs.Where(d => !string.IsNullOrEmpty(d) && Directory.Exists(d)))
            {
                try
                {
                    foreach (var dir in Directory.EnumerateDirectories(ud, "*Halo*")) TryAdd(dir);
                }
                catch { }
            }

            _foundHaloDirs = found;
            return found;
        }

        private string GetStateFilePath() => Path.Combine(_haloDir, ".chimera_suite_state.json");

        private ChimeraState GetLocalChimeraState(string dir)
        {
            var st = new ChimeraState();
            string dll = Path.Combine(dir, "strings.dll");
            st.Installed = TestIsChimeraDll(dll);
            if (st.Installed)
            {
                try
                {
                    var vi = FileVersionInfo.GetVersionInfo(dll);
                    if (!string.IsNullOrWhiteSpace(vi.ProductVersion)) st.Version = vi.ProductVersion.Trim();
                    else if (!string.IsNullOrWhiteSpace(vi.FileVersion)) st.Version = vi.FileVersion.Trim();
                }
                catch { }
                string sf = GetStateFilePath();
                if (string.IsNullOrEmpty(st.Version) && File.Exists(sf))
                {
                    try
                    {
                        var js = new JavaScriptSerializer().Deserialize<Dictionary<string, object>>(File.ReadAllText(sf, Encoding.UTF8));
                        if (js != null && js.TryGetValue("version", out var v)) st.Version = v?.ToString();
                    }
                    catch { }
                }
                if (!File.Exists(Path.Combine(dir, "chimera.ini"))) st.MissingFiles.Add("chimera.ini");
                if (!Directory.Exists(Path.Combine(dir, "fonts"))) st.MissingFiles.Add("fonts\\");
            }
            return st;
        }

        private void RefreshStatus()
        {
            TxtHaloDir.Text = _haloDir;
            _editions = DetectHalo(_haloDir);

            if (_editions.Count == 0)
            {
                SetBadge(BadgeHalo, TxtBadgeHalo, T("BadgeNoHalo"), "#2B1319", "#F87171", "#FCA5A5");
                SetBadge(BadgeChimera, TxtBadgeChimera, T("BadgeChiNone"), "#1E293B", "#475569", "#94A3B8");
                SetBadge(BadgeLAA, TxtBadgeLAA, "LAA: --", "#1E293B", "#475569", "#94A3B8");
                TxtHaloDetail.Text = T("HaloNotFound");
                return;
            }

            bool allOk = _editions.All(e => e.Is110 || e.IsTrial);
            if (allOk) SetBadge(BadgeHalo, TxtBadgeHalo, T("BadgeHaloOk"), "#0D2B23", "#10B981", "#34D399");
            else SetBadge(BadgeHalo, TxtBadgeHalo, T("BadgeHaloOld"), "#2E210C", "#F59E0B", "#FCD34D");

            bool hasLaa = _editions.Any(e => e.LAA);
            if (hasLaa) SetBadge(BadgeLAA, TxtBadgeLAA, "LAA: ON (4GB)", "#0D2B23", "#10B981", "#34D399");
            else SetBadge(BadgeLAA, TxtBadgeLAA, "LAA: OFF (2GB)", "#1E293B", "#475569", "#CBD5E1");

            TxtHaloDetail.Text = string.Join("  |  ", _editions.Select(e => $"{e.Name} ({e.Version})"));

            var cs = GetLocalChimeraState(_haloDir);
            if (cs.Installed)
            {
                string v = string.IsNullOrEmpty(cs.Version) ? "OK" : cs.Version;
                if (cs.MissingFiles.Count > 0)
                    SetBadge(BadgeChimera, TxtBadgeChimera, T("BadgeChiMiss"), "#2E210C", "#F59E0B", "#FCD34D");
                else
                    SetBadge(BadgeChimera, TxtBadgeChimera, string.Format(T("BadgeChiVer"), v), "#0F2740", "#38BDF8", "#7DD3FC");
            }
            else
            {
                SetBadge(BadgeChimera, TxtBadgeChimera, T("BadgeChiNone"), "#1E293B", "#475569", "#CBD5E1");
            }

            LoadIniToUi();
        }

        private static string SetIniKeyInSection(string content, string section, string key, string value)
        {
            string secPattern = @"(?ms)(^\[" + Regex.Escape(section) + @"\].*?)(?=^\[|\z)";
            if (!Regex.IsMatch(content, secPattern))
                return content.TrimEnd() + $"\r\n\r\n[{section}]\r\n{key}={value}\r\n";

            return Regex.Replace(content, secPattern, m =>
            {
                string block = m.Value;
                string keyPat = @"(?m)^;?" + Regex.Escape(key) + @"\s*=.*$";
                if (Regex.IsMatch(block, keyPat))
                    return Regex.Replace(block, keyPat, $"{key}={value}", RegexOptions.None, TimeSpan.FromSeconds(2));
                return block.TrimEnd() + $"\r\n{key}={value}\r\n";
            }, RegexOptions.None, TimeSpan.FromSeconds(2));
        }

        private static string GetIniKeyInSection(string content, string section, string key, string defVal)
        {
            string secPattern = @"(?ms)(^\[" + Regex.Escape(section) + @"\].*?)(?=^\[|\z)";
            var m = Regex.Match(content, secPattern);
            if (m.Success)
            {
                var km = Regex.Match(m.Value, @"(?m)^" + Regex.Escape(key) + @"\s*=\s*(.+)$");
                if (km.Success) return km.Groups[1].Value.Trim();
            }
            return defVal;
        }

        private void LoadIniToUi()
        {
            string iniPath = Path.Combine(_haloDir, "chimera.ini");
            if (File.Exists(iniPath))
            {
                try
                {
                    string c = File.ReadAllText(iniPath, Encoding.UTF8);
                    ChkConsole.IsChecked = GetIniKeyInSection(c, "halo", "console", "1") == "1";
                    ChkOptimal.IsChecked = GetIniKeyInSection(c, "halo", "optimal_defaults", "1") == "1";
                    ChkBgPlay.IsChecked = GetIniKeyInSection(c, "halo", "background_playback", "1") == "1";
                    ChkSkipIntro.IsChecked = GetIniKeyInSection(c, "halo", "intro_videos", "0") != "1";
                    ChkAutoQuery.IsChecked = GetIniKeyInSection(c, "server_list", "auto_query", "1") == "1";
                    ChkMapCompat.IsChecked = GetIniKeyInSection(c, "maps", "map_compatibility_list", "1") == "1";
                    ChkMenuMusic.IsChecked = GetIniKeyInSection(c, "halo", "main_menu_music", "1") == "0";
                    ChkMultiInst.IsChecked = GetIniKeyInSection(c, "halo", "multiple_instances", "0") == "1";
                    ChkVsync.IsChecked = GetIniKeyInSection(c, "video_mode", "vsync", "0") == "1";
                    ChkWindowed.IsChecked = GetIniKeyInSection(c, "video_mode", "windowed", "0") == "1";
                    ChkBorderless.IsChecked = GetIniKeyInSection(c, "video_mode", "borderless", "0") == "1";
                    ChkLua.IsChecked = GetIniKeyInSection(c, "memory", "load_embedded_lua", "0") == "1";
                    ChkRamBuf.IsChecked = GetIniKeyInSection(c, "memory", "enable_map_memory_buffer", "0") == "1";
                    ChkMemBench.IsChecked = GetIniKeyInSection(c, "memory", "benchmark", "0") == "1";
                    ChkHotkeys.IsChecked = GetIniKeyInSection(c, "hotkey", "enabled", "0") == "1";
                    string af = GetIniKeyInSection(c, "video_mode", "af_level", "16");
                    CmbAf.SelectedIndex = af == "8" ? 1 : af == "4" ? 2 : 0;
                    TxtMapSize.Text = GetIniKeyInSection(c, "memory", "map_size", "1024");
                    TxtWidth.Text = GetIniKeyInSection(c, "video_mode", "width", "auto");
                    TxtHeight.Text = GetIniKeyInSection(c, "video_mode", "height", "auto");
                    TxtRefresh.Text = GetIniKeyInSection(c, "video_mode", "refresh_rate", "0");
                }
                catch { }
            }
            LoadCommandsFromInit();
        }

        private void LoadCommandsFromInit()
        {
            string initPath = Path.Combine(_haloDir, "chimera_init.txt");
            if (!File.Exists(initPath)) return;
            try
            {
                var map = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
                foreach (var ln in File.ReadAllLines(initPath, Encoding.UTF8))
                {
                    string t = ln.Trim();
                    if (string.IsNullOrEmpty(t) || t.StartsWith("//") || t.StartsWith(";")) continue;
                    var parts = Regex.Split(t, @"\s+", RegexOptions.None);
                    if (parts.Length >= 2) map[parts[0]] = string.Join(" ", parts.Skip(1)).Trim();
                }
                bool IsOn(string k) => map.TryGetValue(k, out var v) && (v == "1" || v.Equals("true", StringComparison.OrdinalIgnoreCase));

                string ws = map.TryGetValue("chimera_widescreen_fix", out var wsv) ? wsv : "0";
                CmbWidescreen.SelectedIndex = ws == "1" ? 1 : ws == "2" ? 2 : ws == "3" ? 3 : 0;
                TxtFov.Text = map.TryGetValue("chimera_fov", out var fov) ? fov : "";
                TxtThrottleFps.Text = map.TryGetValue("chimera_throttle_fps", out var fps) ? fps : "0";

                ChkCmdAf.IsChecked = IsOn("chimera_af");
                ChkCmdUncapCin.IsChecked = IsOn("chimera_uncap_cinematic");
                ChkCmdModelDet.IsChecked = IsOn("chimera_model_detail");
                ChkCmdLockFpFov.IsChecked = IsOn("chimera_lock_fp_model_fov");
                ChkCmdNoZoomBlur.IsChecked = IsOn("chimera_block_zoom_blur");
                ChkCmdNoLetterbox.IsChecked = IsOn("chimera_block_letterbox");
                ChkCmdSplitHud.IsChecked = IsOn("chimera_split_screen_hud");
                ChkCmdShowFps.IsChecked = IsOn("chimera_show_fps");
                ChkCmdShowTimer.IsChecked = IsOn("chimera_show_timer");
                ChkCmdShowCoords.IsChecked = IsOn("chimera_show_coordinates");
                ChkCmdNoMouseAcc.IsChecked = IsOn("chimera_block_mouse_acceleration");
                ChkCmdAimAssist.IsChecked = IsOn("chimera_aim_assist");
                ChkCmdNoAutoCenter.IsChecked = IsOn("chimera_block_auto_center");
                ChkCmdAutoUncrouch.IsChecked = IsOn("chimera_auto_uncrouch");
                ChkCmdShrinkWeap.IsChecked = IsOn("chimera_shrink_empty_weapons");
                ChkCmdSpamJoin.IsChecked = IsOn("chimera_spam_to_join");
                ChkCmdDevmode.IsChecked = IsOn("chimera_devmode");
                ChkCmdAllPass.IsChecked = IsOn("chimera_allow_all_passengers");
                ChkCmdNoLoadScr.IsChecked = IsOn("chimera_block_loading_screen");
                ChkCmdNoHoldF1.IsChecked = IsOn("chimera_block_hold_f1");
                ChkCmdNoGtInd.IsChecked = IsOn("chimera_block_gametype_indicator");
                ChkCmdNoGtRules.IsChecked = IsOn("chimera_block_gametype_rules");
                ChkCmdNoQuotes.IsChecked = IsOn("chimera_block_button_quotes");
                ChkCmdStreamer.IsChecked = IsOn("chimera_block_server_ip");
            }
            catch { }
        }

        private void SaveCommandsToInit()
        {
            string initPath = Path.Combine(_haloDir, "chimera_init.txt");
            var lines = new List<string>
            {
                "// Chimera Deployment Suite v6.0 — Auto-generated commands",
                $"chimera_language {_lang}"
            };
            if (CmbWidescreen.SelectedIndex > 0) lines.Add($"chimera_widescreen_fix {CmbWidescreen.SelectedIndex}");
            string fov = TxtFov.Text.Trim();
            if (!string.IsNullOrEmpty(fov)) lines.Add($"chimera_fov {fov}");
            string fps = TxtThrottleFps.Text.Trim();
            if (!string.IsNullOrEmpty(fps) && fps != "0" && Regex.IsMatch(fps, @"^\d+$")) lines.Add($"chimera_throttle_fps {fps}");

            void AddIf(CheckBox cb, string cmd) { if (cb.IsChecked == true) lines.Add(cmd); }
            AddIf(ChkCmdAf, "chimera_af 1");
            AddIf(ChkCmdUncapCin, "chimera_uncap_cinematic 1");
            AddIf(ChkCmdModelDet, "chimera_model_detail 1");
            AddIf(ChkCmdLockFpFov, "chimera_lock_fp_model_fov 1");
            AddIf(ChkCmdNoZoomBlur, "chimera_block_zoom_blur 1");
            AddIf(ChkCmdNoLetterbox, "chimera_block_letterbox 1");
            AddIf(ChkCmdSplitHud, "chimera_split_screen_hud 1");
            AddIf(ChkCmdShowFps, "chimera_show_fps 1");
            AddIf(ChkCmdShowTimer, "chimera_show_timer 1");
            AddIf(ChkCmdShowCoords, "chimera_show_coordinates 1");
            AddIf(ChkCmdNoMouseAcc, "chimera_block_mouse_acceleration 1");
            AddIf(ChkCmdAimAssist, "chimera_aim_assist 1");
            AddIf(ChkCmdNoAutoCenter, "chimera_block_auto_center 1");
            AddIf(ChkCmdAutoUncrouch, "chimera_auto_uncrouch 1");
            AddIf(ChkCmdShrinkWeap, "chimera_shrink_empty_weapons 1");
            AddIf(ChkCmdSpamJoin, "chimera_spam_to_join 1");
            AddIf(ChkCmdDevmode, "chimera_devmode 1");
            AddIf(ChkCmdAllPass, "chimera_allow_all_passengers 1");
            AddIf(ChkCmdNoLoadScr, "chimera_block_loading_screen 1");
            AddIf(ChkCmdNoHoldF1, "chimera_block_hold_f1 1");
            AddIf(ChkCmdNoGtInd, "chimera_block_gametype_indicator 1");
            AddIf(ChkCmdNoGtRules, "chimera_block_gametype_rules 1");
            AddIf(ChkCmdNoQuotes, "chimera_block_button_quotes 1");
            if (ChkCmdStreamer.IsChecked == true)
            {
                lines.Add("chimera_block_server_ip 1");
                lines.Add("chimera_chat_block_ips 1");
            }
            File.WriteAllLines(initPath, lines, Utf8NoBom);
        }

        private bool SaveUiSettingsToIni()
        {
            string iniPath = Path.Combine(_haloDir, "chimera.ini");
            if (!File.Exists(iniPath)) return false;

            string c = File.ReadAllText(iniPath, Encoding.UTF8);
            SaveCommandsToInit();
            c = SetIniKeyInSection(c, "halo", "exec", "chimera_init.txt");

            c = SetIniKeyInSection(c, "font_override", "enabled", "1");
            if (_lang == "es")
            {
                c = SetIniKeyInSection(c, "font_override", "system_font_family", "Bahnschrift SemiCondensed");
                c = SetIniKeyInSection(c, "font_override", "system_font_weight", "700");
                c = SetIniKeyInSection(c, "font_override", "system_font_size", "19");
                c = SetIniKeyInSection(c, "font_override", "system_font_y_offset", "1");
                c = SetIniKeyInSection(c, "font_override", "large_font_family", "Bahnschrift SemiCondensed");
                c = SetIniKeyInSection(c, "font_override", "large_font_weight", "700");
                c = SetIniKeyInSection(c, "font_override", "large_font_size", "19");
                c = SetIniKeyInSection(c, "font_override", "large_font_offset_y", "1");
                c = SetIniKeyInSection(c, "font_override", "small_font_family", "Bahnschrift SemiCondensed");
                c = SetIniKeyInSection(c, "font_override", "small_font_weight", "700");
                c = SetIniKeyInSection(c, "font_override", "small_font_size", "15");
                c = SetIniKeyInSection(c, "font_override", "small_font_offset_y", "3");
                c = SetIniKeyInSection(c, "font_override", "smaller_font_family", "Bahnschrift SemiCondensed");
                c = SetIniKeyInSection(c, "font_override", "smaller_font_weight", "700");
                c = SetIniKeyInSection(c, "font_override", "smaller_font_size", "11");
            }
            else
            {
                c = SetIniKeyInSection(c, "font_override", "system_font_family", "Interstate-Bold");
                c = SetIniKeyInSection(c, "font_override", "system_font_weight", "400");
                c = SetIniKeyInSection(c, "font_override", "system_font_size", "20");
                c = SetIniKeyInSection(c, "font_override", "system_font_y_offset", "1");
                c = SetIniKeyInSection(c, "font_override", "large_font_family", "Interstate-Bold");
                c = SetIniKeyInSection(c, "font_override", "large_font_weight", "400");
                c = SetIniKeyInSection(c, "font_override", "large_font_size", "20");
                c = SetIniKeyInSection(c, "font_override", "large_font_offset_y", "1");
                c = SetIniKeyInSection(c, "font_override", "small_font_family", "Interstate-Bold");
                c = SetIniKeyInSection(c, "font_override", "small_font_weight", "400");
                c = SetIniKeyInSection(c, "font_override", "small_font_size", "15");
                c = SetIniKeyInSection(c, "font_override", "small_font_offset_y", "3");
                c = SetIniKeyInSection(c, "font_override", "smaller_font_family", "Interstate-Bold");
                c = SetIniKeyInSection(c, "font_override", "smaller_font_weight", "400");
                c = SetIniKeyInSection(c, "font_override", "smaller_font_size", "11");
            }

            string B(CheckBox cb) => cb.IsChecked == true ? "1" : "0";
            c = SetIniKeyInSection(c, "halo", "console", B(ChkConsole));
            c = SetIniKeyInSection(c, "halo", "optimal_defaults", B(ChkOptimal));
            c = SetIniKeyInSection(c, "halo", "background_playback", B(ChkBgPlay));
            c = SetIniKeyInSection(c, "halo", "intro_videos", ChkSkipIntro.IsChecked == true ? "0" : "1");
            c = SetIniKeyInSection(c, "halo", "main_menu_music", ChkMenuMusic.IsChecked == true ? "0" : "1");
            c = SetIniKeyInSection(c, "halo", "multiple_instances", B(ChkMultiInst));
            c = SetIniKeyInSection(c, "server_list", "auto_query", B(ChkAutoQuery));
            c = SetIniKeyInSection(c, "maps", "map_compatibility_list", B(ChkMapCompat));
            c = SetIniKeyInSection(c, "video_mode", "vsync", B(ChkVsync));
            c = SetIniKeyInSection(c, "video_mode", "windowed", (ChkWindowed.IsChecked == true || ChkBorderless.IsChecked == true) ? "1" : "0");
            c = SetIniKeyInSection(c, "video_mode", "borderless", B(ChkBorderless));
            string afVal = CmbAf.SelectedIndex == 1 ? "8" : CmbAf.SelectedIndex == 2 ? "4" : "16";
            c = SetIniKeyInSection(c, "video_mode", "af_level", afVal);
            if (!string.IsNullOrWhiteSpace(TxtWidth.Text)) c = SetIniKeyInSection(c, "video_mode", "width", TxtWidth.Text.Trim());
            if (!string.IsNullOrWhiteSpace(TxtHeight.Text)) c = SetIniKeyInSection(c, "video_mode", "height", TxtHeight.Text.Trim());
            if (Regex.IsMatch(TxtRefresh.Text.Trim(), @"^\d+$")) c = SetIniKeyInSection(c, "video_mode", "refresh_rate", TxtRefresh.Text.Trim());
            c = SetIniKeyInSection(c, "memory", "load_embedded_lua", B(ChkLua));
            c = SetIniKeyInSection(c, "memory", "enable_map_memory_buffer", B(ChkRamBuf));
            c = SetIniKeyInSection(c, "memory", "benchmark", B(ChkMemBench));
            if (Regex.IsMatch(TxtMapSize.Text.Trim(), @"^\d+$")) c = SetIniKeyInSection(c, "memory", "map_size", TxtMapSize.Text.Trim());
            c = SetIniKeyInSection(c, "hotkey", "enabled", B(ChkHotkeys));

            File.WriteAllText(iniPath, c, Utf8NoBom);
            return true;
        }

        private bool EnsureHaloClosed()
        {
            var procs = Process.GetProcessesByName("halo").Concat(Process.GetProcessesByName("haloce")).ToList();
            if (procs.Count == 0) return true;
            string msg = _lang == "es"
                ? "Halo está abierto y bloquea strings.dll.\r\n¿Deseas cerrarlo automáticamente para continuar?"
                : "Halo is currently running and locks strings.dll.\r\nClose Halo automatically to continue?";
            if (MessageBox.Show(msg, "Halo", MessageBoxButton.YesNo, MessageBoxImage.Warning) == MessageBoxResult.Yes)
            {
                foreach (var p in procs) { try { p.Kill(); } catch { } }
                System.Threading.Thread.Sleep(800);
                return true;
            }
            return false;
        }

        private List<string> RunHaloIntegrityCheck()
        {
            var rep = new List<string>
            {
                $"=== CHIMERA UNSC DIAGNOSTIC REPORT ({DateTime.Now:yyyy-MM-dd HH:mm:ss}) ===",
                $"HaloDir: {_haloDir}"
            };
            if (_editions.Count == 0) { LogErr(T("HaloNotFound")); return rep; }

            foreach (var ed in _editions)
                rep.Add($"Edition: {ed.Name} | Version: {ed.Version} | 1.0.10: {ed.Is110} | LAA: {ed.LAA}");

            var missing = new List<string>();
            foreach (var f in new[] { "binkw32.dll", "ogg.dll", "vorbis.dll", "vorbisfile.dll" })
                if (!File.Exists(Path.Combine(_haloDir, f))) missing.Add(f);
            foreach (var d in new[] { "maps", "shaders", "controls" })
                if (!Directory.Exists(Path.Combine(_haloDir, d))) missing.Add(d + "\\");

            var reqMaps = new List<string> { @"maps\bitmaps.map", @"maps\sounds.map", @"maps\ui.map" };
            if (_editions.Any(e => e.Type == "CE")) reqMaps.Add(@"maps\loc.map");
            foreach (var m in reqMaps)
                if (!File.Exists(Path.Combine(_haloDir, m))) missing.Add(m);

            foreach (var bad in new[] { @"controls\strings.dll", @"controls\chimera.ini" })
            {
                string bp = Path.Combine(_haloDir, bad);
                if (File.Exists(bp))
                {
                    try { File.Delete(bp); LogOk($"Auto-fix: eliminado duplicado mal ubicado '{bad}'."); rep.Add($"FIXED: Removed {bad}"); } catch { }
                }
            }

            string modsDir = Path.Combine(_haloDir, "mods");
            if (!Directory.Exists(modsDir)) { Directory.CreateDirectory(modsDir); LogInfo("Carpeta 'mods\\' creada."); }

            foreach (var cp in new[] { @"controls\hac.dll", @"mods\hac.dll", "hac.dll", @"controls\loader.dll", @"mods\loader.dll", "dinput8.dll", @"mods\opensauce.dll", @"controls\opensauce.dll" })
            {
                if (File.Exists(Path.Combine(_haloDir, cp)))
                {
                    LogWarn($"Conflicto detectado: '{cp}' (HAC2/Open Sauce es incompatible con Chimera).");
                    rep.Add($"CONFLICT: {cp}");
                }
            }

            if (_editions.Any(e => e.Type == "PC"))
            {
                string[] ceMaps = { @"maps\custom_bitmaps.map", @"maps\custom_loc.map", @"maps\custom_sounds.map" };
                int present = ceMaps.Count(m => File.Exists(Path.Combine(_haloDir, m)));
                if (present == 3) { LogOk("Soporte de mapas Custom Edition en Retail: ACTIVO (3/3 custom_*.map)."); rep.Add("CE-ON-RETAIL: Active"); }
                else if (present > 0) { LogWarn($"Soporte CE en Retail incompleto ({present}/3)."); rep.Add($"CE-ON-RETAIL: Incomplete ({present}/3)"); }
                else LogInfo("Tip: Para jugar mapas de Custom Edition en Halo PC Retail, copia custom_bitmaps.map, custom_loc.map y custom_sounds.map en maps\\.");
            }

            string winDir = Environment.GetFolderPath(Environment.SpecialFolder.Windows);
            bool dxOk = File.Exists(Path.Combine(winDir, @"System32\d3dx9_43.dll")) || File.Exists(Path.Combine(winDir, @"SysWOW64\d3dx9_43.dll"));
            if (!dxOk) { LogWarn("DirectX 9 (d3dx9_43.dll) no detectado."); rep.Add("WARNING: Missing DirectX 9 runtime"); }

            if (missing.Count > 0) { LogWarn("Faltan archivos de Halo: " + string.Join(", ", missing)); rep.Add("MISSING: " + string.Join(", ", missing)); }
            else { LogOk(_lang == "es" ? "Escaneo completo: todos los archivos esenciales de Halo están íntegros." : "Scan complete: all essential Halo files are intact."); rep.Add("INTEGRITY: OK"); }
            return rep;
        }

        private async Task<Dictionary<string, object>> GetLatestReleaseAsync()
        {
            string json = await Http.GetStringAsync("https://api.github.com/repos/SnowyMouse/chimera/releases/latest");
            _lastRelease = new JavaScriptSerializer().Deserialize<Dictionary<string, object>>(json);
            return _lastRelease;
        }

        private async Task DownloadFileAsync(string url, string destPath)
        {
            using (var resp = await Http.GetAsync(url, HttpCompletionOption.ResponseHeadersRead))
            {
                resp.EnsureSuccessStatusCode();
                using (var src = await resp.Content.ReadAsStreamAsync())
                using (var dst = File.Create(destPath))
                    await src.CopyToAsync(dst);
            }
        }

        private async Task ExtractArchiveAsync(string archivePath, string destDir)
        {
            Directory.CreateDirectory(destDir);
            if (archivePath.EndsWith(".zip", StringComparison.OrdinalIgnoreCase))
            {
                ZipFile.ExtractToDirectory(archivePath, destDir);
                return;
            }
            string sevenZ = new[]
            {
                @"C:\Program Files\7-Zip\7z.exe",
                @"C:\Program Files (x86)\7-Zip\7z.exe",
                Path.Combine(_baseDir, "7zr.exe"),
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "ChimeraSuite", "7zr.exe")
            }.FirstOrDefault(File.Exists);

            if (sevenZ == null)
            {
                string cacheDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "ChimeraSuite");
                Directory.CreateDirectory(cacheDir);
                sevenZ = Path.Combine(cacheDir, "7zr.exe");
                await DownloadFileAsync("https://www.7-zip.org/a/7zr.exe", sevenZ);
            }

            var psi = new ProcessStartInfo
            {
                FileName = sevenZ,
                Arguments = $"x \"{archivePath}\" \"-o{destDir}\" -y",
                CreateNoWindow = true,
                UseShellExecute = false
            };
            using (var p = Process.Start(psi))
            {
                await Task.Run(() => p.WaitForExit());
                if (p.ExitCode != 0) throw new Exception($"7z extraction failed ({p.ExitCode})");
            }
        }

        private void ApplyChimeraPayload(string payloadDir, string versionLabel, string sourceLabel)
        {
            SetProgress(70);
            string targetStrings = Path.Combine(_haloDir, "strings.dll");
            string backupStrings = Path.Combine(_haloDir, "strings-old.dll");
            if (File.Exists(targetStrings) && !File.Exists(backupStrings) && !TestIsChimeraDll(targetStrings))
            {
                File.Copy(targetStrings, backupStrings, true);
                LogOk("Backup: strings-old.dll");
            }

            File.Copy(Path.Combine(payloadDir, "strings.dll"), targetStrings, true);
            LogOk($"strings.dll ({versionLabel})");

            string srcFonts = Path.Combine(payloadDir, "fonts");
            string dstFonts = Path.Combine(_haloDir, "fonts");
            if (Directory.Exists(srcFonts))
            {
                Directory.CreateDirectory(dstFonts);
                foreach (var f in Directory.GetFiles(srcFonts))
                    File.Copy(f, Path.Combine(dstFonts, Path.GetFileName(f)), true);
            }

            string srcIni = Path.Combine(payloadDir, "chimera.ini");
            string dstIni = Path.Combine(_haloDir, "chimera.ini");
            if (File.Exists(srcIni))
            {
                if (!File.Exists(dstIni) || ChkKeepIni.IsChecked != true)
                    File.Copy(srcIni, dstIni, true);
                else
                    File.Copy(srcIni, Path.Combine(_haloDir, "chimera.ini.new"), true);
                SaveUiSettingsToIni();
            }

            string srcDxvk = Path.Combine(payloadDir, "dxvk.conf");
            string dstDxvk = Path.Combine(_haloDir, "dxvk.conf");
            if (File.Exists(srcDxvk) && !File.Exists(dstDxvk)) File.Copy(srcDxvk, dstDxvk, true);

            foreach (var f in Directory.GetFiles(payloadDir, "chimera-compress*.exe"))
                File.Copy(f, Path.Combine(_haloDir, Path.GetFileName(f)), true);

            var stateJson = new JavaScriptSerializer().Serialize(new
            {
                version = versionLabel, source = sourceLabel, language = _lang, updated_at = DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss")
            });
            File.WriteAllText(GetStateFilePath(), stateJson, Utf8NoBom);
            SetProgress(100);
        }

        private async Task RunInstallAsync()
        {
            SetBusy(true); SetProgress(5);
            string tempRoot = null;
            try
            {
                RefreshStatus();
                if (_editions.Count == 0) { LogErr(T("HaloNotFound")); return; }
                if (!EnsureHaloClosed()) return;
                SetProgress(15);
                RunHaloIntegrityCheck();

                if (RbLocal.IsChecked == true)
                {
                    string srcPath = TxtLocalPath.Text.Trim();
                    if (string.IsNullOrEmpty(srcPath) || (!Directory.Exists(srcPath) && !File.Exists(srcPath)))
                        throw new Exception(_lang == "es" ? "Selecciona una carpeta o archivo .7z/.zip válido." : "Select a valid folder or .7z/.zip archive.");

                    string payloadDir;
                    if (Directory.Exists(srcPath))
                    {
                        string dll = Directory.EnumerateFiles(srcPath, "strings.dll", SearchOption.AllDirectories).FirstOrDefault();
                        if (dll == null) throw new Exception("strings.dll not found.");
                        payloadDir = Path.GetDirectoryName(dll);
                    }
                    else
                    {
                        tempRoot = Path.Combine(Path.GetTempPath(), "chimera_loc_" + Guid.NewGuid().ToString("N"));
                        await ExtractArchiveAsync(srcPath, tempRoot);
                        string dll = Directory.EnumerateFiles(tempRoot, "strings.dll", SearchOption.AllDirectories).FirstOrDefault();
                        if (dll == null) throw new Exception("strings.dll not found in archive.");
                        payloadDir = Path.GetDirectoryName(dll);
                    }
                    string vf = Path.Combine(payloadDir, "VERSION.txt");
                    string ver = File.Exists(vf) ? File.ReadAllText(vf).Trim() : "Local";
                    ApplyChimeraPayload(payloadDir, ver, "Local");
                    LogOk($"Chimera {ver} ({_lang.ToUpper()}) OK.");
                }
                else
                {
                    var rel = await GetLatestReleaseAsync();
                    string tag = rel["tag_name"].ToString();
                    var assets = ((object[])rel["assets"]).Cast<Dictionary<string, object>>()
                        .Where(a => a["name"].ToString().EndsWith(".7z", StringComparison.OrdinalIgnoreCase)).ToList();
                    bool isXp = Environment.OSVersion.Version.Major < 6;
                    var asset = isXp
                        ? assets.FirstOrDefault(a => a["name"].ToString().IndexOf("windowsxp", StringComparison.OrdinalIgnoreCase) >= 0) ?? assets.First()
                        : assets.FirstOrDefault(a => a["name"].ToString().IndexOf("windowsxp", StringComparison.OrdinalIgnoreCase) < 0) ?? assets.First();

                    tempRoot = Path.Combine(Path.GetTempPath(), "chimera_dl_" + Guid.NewGuid().ToString("N"));
                    Directory.CreateDirectory(tempRoot);
                    string archivePath = Path.Combine(tempRoot, asset["name"].ToString());
                    string extractDir = Path.Combine(tempRoot, "extracted");

                    SetProgress(30);
                    LogInfo($"Downloading {asset["name"]}...");
                    await DownloadFileAsync(asset["browser_download_url"].ToString(), archivePath);

                    if (asset.TryGetValue("digest", out var digObj) && digObj != null)
                    {
                        string dig = digObj.ToString();
                        if (dig.StartsWith("sha256:", StringComparison.OrdinalIgnoreCase))
                        {
                            string expected = dig.Substring(7).ToLowerInvariant();
                            using (var sha = SHA256.Create())
                            using (var fs = File.OpenRead(archivePath))
                            {
                                string actual = BitConverter.ToString(sha.ComputeHash(fs)).Replace("-", "").ToLowerInvariant();
                                if (actual != expected) throw new Exception("SHA-256 mismatch!");
                                LogOk("SHA-256 OK.");
                            }
                        }
                    }

                    SetProgress(55);
                    await ExtractArchiveAsync(archivePath, extractDir);
                    string dll = Directory.EnumerateFiles(extractDir, "strings.dll", SearchOption.AllDirectories).First();
                    ApplyChimeraPayload(Path.GetDirectoryName(dll), tag, "GitHub");
                    LogOk($"Chimera {tag} ({_lang.ToUpper()}) OK.");
                }
                RefreshStatus();
            }
            catch (Exception ex) { LogErr(ex.Message); SetProgress(0); }
            finally
            {
                try { if (tempRoot != null && Directory.Exists(tempRoot)) Directory.Delete(tempRoot, true); } catch { }
                SetBusy(false);
            }
        }

        private async Task RunCheckUpdatesAsync()
        {
            SetBusy(true); SetProgress(20);
            try
            {
                var rel = await GetLatestReleaseAsync();
                var cs = GetLocalChimeraState(_haloDir);
                SetProgress(100);
                LogOk($"GitHub Latest: {rel["tag_name"]} ({rel["published_at"]})");
                if (cs.Installed && cs.Version == rel["tag_name"].ToString() && cs.MissingFiles.Count == 0)
                    LogOk(_lang == "es" ? "Chimera ya está actualizado al día." : "Chimera is already up to date.");
            }
            catch (Exception ex) { LogErr(ex.Message); SetProgress(0); }
            finally { SetBusy(false); }
        }

        private async Task RunShowChangelogAsync()
        {
            SetBusy(true);
            try
            {
                var rel = _lastRelease ?? await GetLatestReleaseAsync();
                string tag = rel["tag_name"].ToString();
                string body = rel.TryGetValue("body", out var b) && b != null ? b.ToString() : "No release notes.";
                MessageBox.Show($"Chimera {tag}\r\n\r\n{body}", $"Changelog — {tag}", MessageBoxButton.OK, MessageBoxImage.Information);
            }
            catch (Exception ex) { LogErr(ex.Message); }
            finally { SetBusy(false); }
        }

        private void RunUninstall()
        {
            SetBusy(true);
            try
            {
                if (!EnsureHaloClosed()) return;
                string bak = Path.Combine(_haloDir, "strings-old.dll");
                if (!File.Exists(bak)) { LogErr("strings-old.dll not found."); return; }
                File.Copy(bak, Path.Combine(_haloDir, "strings.dll"), true);
                File.Delete(bak);
                if (File.Exists(GetStateFilePath())) File.Delete(GetStateFilePath());
                LogOk(_lang == "es" ? "Chimera desinstalado y strings.dll original restaurado." : "Chimera uninstalled and original strings.dll restored.");
                RefreshStatus();
            }
            catch (Exception ex) { LogErr(ex.Message); }
            finally { SetBusy(false); }
        }

        private void DetectMonitor()
        {
            try
            {
                var bounds = System.Windows.Forms.Screen.PrimaryScreen.Bounds;
                TxtWidth.Text = bounds.Width.ToString();
                TxtHeight.Text = bounds.Height.ToString();
                int hz = 0;
                try
                {
                    using (var searcher = new ManagementObjectSearcher("SELECT CurrentRefreshRate FROM Win32_VideoController"))
                    {
                        foreach (ManagementObject obj in searcher.Get())
                        {
                            int r = Convert.ToInt32(obj["CurrentRefreshRate"] ?? 0);
                            if (r > hz) hz = r;
                        }
                    }
                }
                catch { }
                TxtRefresh.Text = hz.ToString();
                LogOk($"Monitor: {bounds.Width}x{bounds.Height} @ {hz}Hz");
            }
            catch (Exception ex) { LogErr(ex.Message); }
        }

        private void RunPatchLaa()
        {
            try
            {
                if (_editions.Count == 0) { LogErr(T("HaloNotFound")); return; }
                if (!EnsureHaloClosed()) return;
                foreach (var ed in _editions)
                {
                    if (ed.LAA) { LogInfo($"{ed.Name} LAA (4 GB) OK."); continue; }
                    string bak = ed.ExePath + ".bak";
                    if (!File.Exists(bak)) File.Copy(ed.ExePath, bak, true);
                    byte[] bytes = File.ReadAllBytes(ed.ExePath);
                    int peOff = BitConverter.ToInt32(bytes, 0x3C);
                    int charOff = peOff + 22;
                    ushort chars = BitConverter.ToUInt16(bytes, charOff);
                    byte[] nb = BitConverter.GetBytes((ushort)(chars | 0x0020));
                    bytes[charOff] = nb[0];
                    bytes[charOff + 1] = nb[1];
                    File.WriteAllBytes(ed.ExePath, bytes);
                    LogOk($"LAA (4 GB) -> {Path.GetFileName(ed.ExePath)} (backup: {Path.GetFileName(bak)}).");
                }
                RefreshStatus();
            }
            catch (Exception ex) { LogErr(ex.Message); }
        }

        private async Task RunCompressMapAsync()
        {
            try
            {
                string compExe = Path.Combine(_haloDir, "chimera-compress.exe");
                if (!File.Exists(compExe)) compExe = Path.Combine(_baseDir, "chimera_files", "chimera-compress.exe");
                if (!File.Exists(compExe)) { LogErr("chimera-compress.exe not found."); return; }

                var ofd = new OpenFileDialog { InitialDirectory = Path.Combine(_haloDir, "maps"), Filter = "Halo Maps (*.map)|*.map" };
                if (ofd.ShowDialog() != true) return;
                SetBusy(true); SetProgress(40);
                double beforeMb = Math.Round(new FileInfo(ofd.FileName).Length / 1048576.0, 2);
                LogInfo($"Compressing {Path.GetFileName(ofd.FileName)} ({beforeMb} MB)...");
                var psi = new ProcessStartInfo { FileName = compExe, Arguments = $"\"{ofd.FileName}\"", CreateNoWindow = true, UseShellExecute = false };
                using (var p = Process.Start(psi))
                {
                    await Task.Run(() => p.WaitForExit());
                    if (p.ExitCode == 0)
                    {
                        double afterMb = Math.Round(new FileInfo(ofd.FileName).Length / 1048576.0, 2);
                        LogOk($"Compressed: {beforeMb} MB -> {afterMb} MB.");
                        SetProgress(100);
                    }
                    else { LogErr($"chimera-compress exit code {p.ExitCode}."); SetProgress(0); }
                }
            }
            catch (Exception ex) { LogErr(ex.Message); }
            finally { SetBusy(false); }
        }

        private static void OpenUrl(string url)
        {
            try { Process.Start(new ProcessStartInfo { FileName = url, UseShellExecute = true }); } catch { }
        }
    }
}
