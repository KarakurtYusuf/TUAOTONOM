import 'package:flutter_test/flutter_test.dart';
import 'package:tauotonom/main.dart'; // Kendi proje adınla uyumlu olduğundan emin ol

void main() {
  testWidgets('Dashboard smoke test', (WidgetTester tester) async {
    // Kendi yeni sınıfımızı (TUAApp) başlatıyoruz
    await tester.pumpWidget(const LunarDashboard());

    // Ekranda "TUA YER KONTROL" yazısını bulabiliyor muyuz kontrol edelim
    expect(find.textContaining('TUA'), findsWidgets);
  });
}
