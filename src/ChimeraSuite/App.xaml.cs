using System;
using System.Net;
using System.Windows;

namespace ChimeraSuite
{
    public partial class App : Application
    {
        protected override void OnStartup(StartupEventArgs e)
        {
            ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12 | SecurityProtocolType.Tls11 | SecurityProtocolType.Tls;
            DispatcherUnhandledException += (s, ex) =>
            {
                MessageBox.Show(ex.Exception.Message, "Chimera Deployment Suite v6.0", MessageBoxButton.OK, MessageBoxImage.Error);
                ex.Handled = true;
            };
            base.OnStartup(e);
        }
    }
}
