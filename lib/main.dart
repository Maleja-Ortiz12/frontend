import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:ui';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:typed_data';
import 'dart:html' as html; // Solo para WEB
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:url_launcher/url_launcher.dart' as url_launcher;
import 'package:printing/printing.dart';

// CONFIGURACIÓN GLOBAL - Cambia esto para producción
const String apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8000');

class _InvoiceUtility {
  static Uint8List? _logoBytes;

  static String _removeAccents(String str) {
    var withDia = 'ÀÁÂÃÄÅàáâãäåÒÓÔÕÖØòóôõöøÈÉÊËèéêëÇçÌÍÎÏìíîïÙÚÛÜùúûüÿÑñ';
    var withoutDia = 'AAAAAAaaaaaaOOOOOOooooooEEEEeeeeCcIIIIiiiiUUUUuuuuyNn';
    for (int i = 0; i < withDia.length; i++) {
      str = str.replaceAll(withDia[i], withoutDia[i]);
    }
    return str;
  }

  static Future<Uint8List?> _getLogo() async {
    if (_logoBytes != null) return _logoBytes;
    try {
      final data = await rootBundle.load('assets/logo.png');
      _logoBytes = data.buffer.asUint8List();
      return _logoBytes;
    } catch (_) {
      return null;
    }
  }

  static Future<void> generateAndPrintInvoice(dynamic item, String title) async {
    final logoBytes = await _getLogo();
    final pdf = pw.Document();
    
    final double price = (item['price'] ?? item['unit_cost'] ?? 0.0).toDouble();
    final double total = (item['quantity'] * price).toDouble();
    final double paid = (item['paid_amount'] ?? total).toDouble();
    final double balance = total - paid;
    final String buyer = item['buyer'] ?? 'Consumidor Final';
    final String date = item['date'] ?? DateFormat('dd/MM/yyyy').format(DateTime.now());
    
    // Prioritize specific product name
    String displayName = title;
    if (item.containsKey('crop_name') && item['crop_name'] != null && item['crop_name'] != '') {
      displayName = item['crop_name'];
    } else if (item['type'] != null && item['type'] != 'Cosecha' && item['type'] != 'Venta') {
      displayName = item['type'];
    }
    displayName = _removeAccents(displayName);
    final String safeBuyer = _removeAccents(buyer);

    final pw.MemoryImage? logo = logoBytes != null ? pw.MemoryImage(logoBytes) : null;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // HEADER CON LOGO
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  if (logo != null)
                    pw.Container(width: 100, height: 100, child: pw.Image(logo))
                  else
                    pw.Text("AGROSOFT", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 32, color: PdfColors.green900)),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text("FACTURA DE VENTA", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 24, color: PdfColors.green800)),
                      pw.Text("Número: #00${item['id']}"),
                      pw.Text("Fecha: $date"),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 30),
              
              // INFO DEL CLIENTE
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(color: PdfColors.grey100, borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8))),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text("DATOS DEL CLIENTE", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                    pw.SizedBox(height: 5),
                    pw.Text("Nombre: $safeBuyer"),
                  ],
                ),
              ),
              pw.SizedBox(height: 30),

              // TABLA DE PRODUCTOS
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300),
                columnWidths: {
                  0: const pw.FlexColumnWidth(3),
                  1: const pw.FlexColumnWidth(1),
                  2: const pw.FlexColumnWidth(1),
                  3: const pw.FlexColumnWidth(1),
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.green700),
                    children: [
                      pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text("DESCRIPCIÓN", style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold))),
                      pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text("CANT.", style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.center)),
                      pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text("VALOR U.", style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.center)),
                      pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text("TOTAL", style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.center)),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text(displayName)),
                      pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text("${item['quantity']}", textAlign: pw.TextAlign.center)),
                      pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text("\$${price.toStringAsFixed(0)}", textAlign: pw.TextAlign.center)),
                      pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text("\$${total.toStringAsFixed(0)}", textAlign: pw.TextAlign.center)),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 30),

              // RESUMEN DE PAGOS
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Container(
                    width: 250,
                    child: pw.Column(
                      children: [
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text("Valor Total:"),
                            pw.Text("\$${total.toStringAsFixed(2)}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                          ],
                        ),
                        pw.Divider(color: PdfColors.grey300),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text("Monto Pagado:"),
                            pw.Text("\$${paid.toStringAsFixed(2)}"),
                          ],
                        ),
                        pw.SizedBox(height: 5),
                        pw.Container(
                          padding: const pw.EdgeInsets.all(8),
                          decoration: pw.BoxDecoration(color: balance > 0 ? PdfColors.red100 : PdfColors.green100),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text("SALDO PENDIENTE:", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: balance > 0 ? PdfColors.red900 : PdfColors.green900)),
                              pw.Text("\$${balance.toStringAsFixed(2)}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: balance > 0 ? PdfColors.red900 : PdfColors.green900)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              pw.Spacer(),
              pw.Divider(color: PdfColors.grey300),
              pw.Center(
                child: pw.Column(
                  children: [
                    pw.Text("AGROSOFT - Soluciones Digitales para el Campo", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.green700)),
                    pw.Text("¡Gracias por confiar en nosotros!", style: pw.TextStyle(fontStyle: pw.FontStyle.italic, color: PdfColors.grey700)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (PdfPageFormat format) async => pdf.save());
  }

  static Future<void> shareViaWhatsApp(dynamic item, String title) async {
    final double price = (item['price'] ?? item['unit_cost'] ?? 0.0).toDouble();
    final double total = (item['quantity'] * price).toDouble();
    final double paid = (item['paid_amount'] ?? total).toDouble();
    final double balance = total - paid;
    final String buyer = item['buyer'] ?? 'Cliente';
    
    String message = "*FACTURA AGROSOFT*%0A"
        "*Cliente:* $buyer%0A"
        "*Producto:* $title%0A"
        "*Cantidad:* ${item['quantity']}%0A"
        "*Total:* \$${total.toStringAsFixed(2)}%0A"
        "*Pagado:* \$${paid.toStringAsFixed(2)}%0A"
        "*Saldo:* \$${balance.toStringAsFixed(2)}";
        
    if (balance > 0) {
      message += "%0A%0A_Recordatorio: Tiene un saldo pendiente de \$${balance.toStringAsFixed(2)}._";
    }

    final String url = "https://wa.me/?text=$message";
    if (await url_launcher.canLaunchUrl(Uri.parse(url))) {
      await url_launcher.launchUrl(Uri.parse(url), mode: url_launcher.LaunchMode.externalApplication);
    }
  }
}

void main() {
  runApp(const AgrosoftApp());
}

class AgrosoftApp extends StatelessWidget {
  const AgrosoftApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Agrosoft',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D6B)),
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
      ),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('es', 'ES')],
      home: const LoginPage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9), Color(0xFFBBDEFB)],
            stops: [0.0, 0.4, 1.0],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Determinamos el número de columnas: 4 en desktop, 2 en móvil
              int crossAxisCount = constraints.maxWidth > 1000 ? 4 : 2;
              
              // Ajustamos el aspect ratio para que las cards no se estiren demasiado
              double aspectRatio = constraints.maxWidth > 1000 ? 1.1 : 0.75;

              return SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: constraints.maxWidth > 1200 ? 80.0 : 20.0, 
                    vertical: 30.0
                  ),
                  child: Column(
                    children: [
                      // LOGO HEADER (Centrado y en Fila)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(
                            'assets/logo.png',
                            height: constraints.maxWidth > 800 ? 220 : 140,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(width: 20),
                          Text(
                            'Agrosoft',
                            style: GoogleFonts.poppins(
                              fontSize: constraints.maxWidth > 800 ? 56 : 32,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF1E5648),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),

                      // SECCIÓN DE BIENVENIDA Y CERRAR SESIÓN
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: SelectableText(
                              '¡Hola, Administrador!',
                              style: GoogleFonts.poppins(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF2C3E50),
                              ),
                            ),
                          ),
                          Tooltip(
                            message: 'Cerrar sesión',
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.logout, color: Colors.white, size: 20),
                              label: Text('Salir', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1E5648),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 3,
                              ),
                              onPressed: () {
                                Navigator.pushAndRemoveUntil(
                                  context, 
                                  MaterialPageRoute(builder: (context) => const LoginPage()),
                                  (route) => false,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 25),

                      // DASHBOARD MAIN GRID
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 20,
                        mainAxisSpacing: 20,
                        childAspectRatio: aspectRatio,
                        children: [
                          _MainModuleCard(
                            title: 'GANADERÍA',
                            subtitle: 'Gestión de ganado',
                            buttonText: 'Entrar',
                            colorStart: const Color(0xFF4CAF50),
                            colorEnd: const Color(0xFF2E7D32),
                            icon: FontAwesomeIcons.cow,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const GanaderiaDashboardPage())),
                          ),
                          _MainModuleCard(
                            title: 'CULTIVOS',
                            subtitle: 'Gestión agrícola',
                            buttonText: 'Entrar',
                            colorStart: const Color(0xFF81C784),
                            colorEnd: const Color(0xFF66BB6A),
                            icon: FontAwesomeIcons.seedling,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const AgriculturaDashboardPage())),
                          ),
                          _MainModuleCard(
                            title: 'GASTOS',
                            subtitle: 'Control de costos',
                            buttonText: 'Entrar',
                            colorStart: const Color(0xFFFFB74D),
                            colorEnd: const Color(0xFFFF9800),
                            icon: FontAwesomeIcons.sackDollar,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ExpensesPage())),
                          ),
                          _MainModuleCard(
                            title: 'FINANZAS',
                            subtitle: 'Estado financiero',
                            buttonText: 'Entrar',
                            colorStart: const Color(0xFF42A5F5),
                            colorEnd: const Color(0xFF1976D2),
                            icon: FontAwesomeIcons.chartLine,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ReportsPage())),
                          ),
                          _MainModuleCard(
                            title: 'PERSONAL',
                            subtitle: 'Gestión de pagos',
                            buttonText: 'Entrar',
                            colorStart: const Color(0xFF9575CD),
                            colorEnd: const Color(0xFF5E35B1),
                            icon: FontAwesomeIcons.users,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const StaffPage())),
                          ),
                        ],
                      ),
                      const SizedBox(height: 30),
                      _HealthAlertsSection(),
                      const SizedBox(height: 20),
                      _PendingPaymentsSection(),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  final String title;
  final Color color;
  final IconData icon;
  final String content;
  final String? buttonText;
  final Color? buttonColor;
  final VoidCallback onPressed;

  const _DashboardCard({
    required this.title,
    required this.color,
    required this.icon,
    required this.content,
    this.buttonText,
    this.buttonColor,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.2),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 28),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  content,
                  style: GoogleFonts.poppins(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 13,
                    height: 1.2,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MainModuleCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String buttonText;
  final Color colorStart;
  final Color colorEnd;
  final dynamic icon;
  final VoidCallback onPressed;

  const _MainModuleCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.buttonText,
    required this.colorStart,
    required this.colorEnd,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colorStart, colorEnd],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colorEnd.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: LayoutBuilder(
              builder: (context, cardConstraints) {
                double iconSize = cardConstraints.maxHeight * 0.25;
                if (iconSize > 55) iconSize = 55;
                if (iconSize < 30) iconSize = 30;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    FaIcon(icon, color: Colors.white, size: iconSize),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 22,
                            letterSpacing: 0.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: GoogleFonts.poppins(
                            color: Colors.white.withOpacity(0.95),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            buttonText,
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 12),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactActivityCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final dynamic iconData;
  final Color iconColor;

  const _CompactActivityCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.iconData,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          FaIcon(iconData, color: iconColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: const Color(0xFF1B1B1B),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    color: Colors.grey.shade700,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class GanaderiaDashboardPage extends StatelessWidget {
  const GanaderiaDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Ganadería'),
        backgroundColor: const Color(0xFF4CAF50),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9), Color(0xFFBBDEFB)],
            stops: [0.0, 0.4, 1.0],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              int crossAxisCount = constraints.maxWidth > 1000 ? 4 : 2;
              double aspectRatio = constraints.maxWidth > 1000 ? 1.1 : 0.75;

              return SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: constraints.maxWidth > 1200 ? 80.0 : 20.0, 
                    vertical: 30.0
                  ),
                  child: Column(
                    children: [
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 20,
                        mainAxisSpacing: 20,
                        childAspectRatio: aspectRatio,
                        children: [
                          _MainModuleCard(
                            title: 'MIS ANIMALES',
                            subtitle: 'Gestión de animales',
                            buttonText: 'Ver',
                            colorStart: const Color(0xFF4CAF50),
                            colorEnd: const Color(0xFF2E7D32),
                            icon: FontAwesomeIcons.cow,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const AnimalsPage())),
                          ),
                          _MainModuleCard(
                            title: 'SALUD',
                            subtitle: 'Alertas y vacunas',
                            buttonText: 'Ver',
                            colorStart: const Color(0xFFE57373),
                            colorEnd: const Color(0xFFD32F2F),
                            icon: FontAwesomeIcons.briefcaseMedical,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const VaccinesPage())),
                          ),
                          _MainModuleCard(
                            title: 'REPRODUCCIÓN',
                            subtitle: 'Gestaciones y partos',
                            buttonText: 'Ver',
                            colorStart: const Color(0xFFF06292),
                            colorEnd: const Color(0xFFC2185B),
                            icon: FontAwesomeIcons.venusMars,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const InseminationPage())),
                          ),
                          _MainModuleCard(
                            title: 'PREDICCIONES',
                            subtitle: 'Estimaciones',
                            buttonText: 'Ver',
                            colorStart: const Color(0xFFFFB74D),
                            colorEnd: const Color(0xFFF57C00),
                            icon: FontAwesomeIcons.chartLine,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const PredictionsPage())),
                          ),
                          _MainModuleCard(
                            title: 'VENTA DE LECHE',
                            subtitle: 'Registro diario',
                            buttonText: 'Entrar',
                            colorStart: const Color(0xFF64B5F6),
                            colorEnd: const Color(0xFF1565C0),
                            icon: FontAwesomeIcons.bottleWater,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const MilkSalesPage())),
                          ),
                          _MainModuleCard(
                            title: 'VENTAS GANADO',
                            subtitle: 'Animales y otros',
                            buttonText: 'Ver',
                            colorStart: const Color(0xFF7E57C2),
                            colorEnd: const Color(0xFF5E35B1),
                            icon: FontAwesomeIcons.moneyBillTrendUp,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SalesPage(initialIndex: 0))),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class AgriculturaDashboardPage extends StatelessWidget {
  const AgriculturaDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Agricultura'),
        backgroundColor: const Color(0xFF81C784),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9), Color(0xFFBBDEFB)],
            stops: [0.0, 0.4, 1.0],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              int crossAxisCount = constraints.maxWidth > 1000 ? 4 : 2;
              double aspectRatio = constraints.maxWidth > 1000 ? 1.1 : 0.75;

              return SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: constraints.maxWidth > 1200 ? 80.0 : 20.0, 
                    vertical: 30.0
                  ),
                  child: Column(
                    children: [
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 20,
                        mainAxisSpacing: 20,
                        childAspectRatio: aspectRatio,
                        children: [
                          _MainModuleCard(
                            title: 'CULTIVOS',
                            subtitle: 'Lotes y siembras',
                            buttonText: 'Ver',
                            colorStart: const Color(0xFF81C784),
                            colorEnd: const Color(0xFF388E3C),
                            icon: FontAwesomeIcons.leaf,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CropsPage())),
                          ),
                          _MainModuleCard(
                            title: 'RIEGOS',
                            subtitle: 'Programación',
                            buttonText: 'Ver',
                            colorStart: const Color(0xFF64B5F6),
                            colorEnd: const Color(0xFF1976D2),
                            icon: FontAwesomeIcons.droplet,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const IrrigationsPage())),
                          ),
                          _MainModuleCard(
                            title: 'FERTILIZACIÓN',
                            subtitle: 'Sugerencias',
                            buttonText: 'Ver',
                            colorStart: const Color(0xFF4DB6AC),
                            colorEnd: const Color(0xFF00796B),
                            icon: FontAwesomeIcons.flask,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const FertilizationsPage())),
                          ),
                          _MainModuleCard(
                            title: 'PLAGAS',
                            subtitle: 'Control interno',
                            buttonText: 'Ver',
                            colorStart: const Color(0xFFE57373),
                            colorEnd: const Color(0xFFD32F2F),
                            icon: FontAwesomeIcons.bug,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const PestsPage())),
                          ),
                          _MainModuleCard(
                            title: 'COSECHAS',
                            subtitle: 'Registro final',
                            buttonText: 'Ver',
                            colorStart: const Color(0xFFFF8A65),
                            colorEnd: const Color(0xFFE64A19),
                            icon: FontAwesomeIcons.tractor,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const HarvestsPage())),
                          ),
                          _MainModuleCard(
                            title: 'VENTAS AGRO',
                            subtitle: 'Cosechas y más',
                            buttonText: 'Ver',
                            colorStart: const Color(0xFFFF7043),
                            colorEnd: const Color(0xFFE64A19),
                            icon: FontAwesomeIcons.cow,
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SalesPage(initialIndex: 1))),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class AnimalsPage extends StatefulWidget {
  const AnimalsPage({super.key});

  @override
  State<AnimalsPage> createState() => _AnimalsPageState();
}

class _AnimalsPageState extends State<AnimalsPage> {
  List<dynamic> animals = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchAnimals();
  }

  Future<void> fetchAnimals() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/animals/?include_inactive=true'));
      if (response.statusCode == 200) {
        setState(() {
          animals = json.decode(response.body);
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _deleteAnimal(int id) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Eliminación'),
        content: const Text('¿Está seguro de que desea eliminar este animal permanentemente? Esta acción borrará también todos sus registros de salud y peso.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCELAR')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ELIMINAR', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      try {
        final response = await http.delete(Uri.parse('$apiBaseUrl/animals/$id'));
        if (response.statusCode == 200 || response.statusCode == 204) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Animal eliminado')));
          fetchAnimals();
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al eliminar')));
      }
    }
  }

  Future<void> _updateAnimal(int id, Map<String, dynamic> data) async {
    try {
      final response = await http.patch(
        Uri.parse('$apiBaseUrl/animals/$id'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(data),
      );
      if (response.statusCode == 200) {
        fetchAnimals();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(data.containsKey('status') ? '¡Animal dado de baja exitosamente!' : '¡Categoría actualizada!')),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error de conexión')),
        );
      }
    }
  }

  Color _getCategoryColor(String? category) {
    switch (category) {
      case 'Ternera': return Colors.orange;
      case 'Novilla': return Colors.purple;
      case 'Vaca': return Colors.green;
      case 'Toro': return Colors.blue.shade800;
      default: return Colors.grey;
    }
  }

  IconData _getCategoryIcon(String? category) {
    switch (category) {
      case 'Ternera': return Icons.child_care;
      case 'Novilla': return Icons.pets;
      case 'Vaca': return Icons.female;
      case 'Toro': return Icons.male;
      default: return Icons.help_outline;
    }
  }

  List<String> _getTransitionOptions(String? category) {
    switch (category) {
      case 'Ternera': return ['Novilla'];
      case 'Novilla': return ['Vaca'];
      default: return [];
    }
  }

  Future<void> _pickAndUploadImage(int animalId) async {
    final picker = ImagePicker();
    
    // Mostrar diálogo de selección
    final ImageSource? source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Seleccionar fuente'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('¿Desde dónde desea subir la foto?'),
            if (kIsWeb) ...[
              const SizedBox(height: 10),
              Text(
                'Nota: En computadoras (Edge/Chrome), la opción de cámara puede abrir el explorador de archivos.',
                style: TextStyle(fontSize: 12, color: Colors.orange.shade800, fontStyle: FontStyle.italic),
              ),
            ],
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(context, ImageSource.camera),
            icon: const Icon(Icons.camera_alt),
            label: const Text('Cámara'),
          ),
          TextButton.icon(
            onPressed: () => Navigator.pop(context, ImageSource.gallery),
            icon: const Icon(Icons.photo_library),
            label: const Text('Galería'),
          ),
        ],
      ),
    );

    if (source == null) return;

    final XFile? image = await picker.pickImage(source: source);
    if (image != null) {
      final bytes = await image.readAsBytes();
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$apiBaseUrl/animals/$animalId/image'),
      );
      
      request.files.add(http.MultipartFile.fromBytes(
        'file', 
        bytes, 
        filename: image.name
      ));

      try {
        var response = await request.send();
        if (response.statusCode == 200) {
          fetchAnimals();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('¡Imagen subida con éxito!'), backgroundColor: Colors.green),
            );
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Error al subir imagen'), backgroundColor: Colors.red),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Error de conexión'), backgroundColor: Colors.orange),
          );
        }
      }
    }
  }

  void _showRemovalDialog(int animalId, String animalName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Dar de baja: $animalName'),
        content: const Text('Seleccione la razón de la baja:'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _updateAnimal(animalId, {
                'status': 'Muerto',
                'removal_date': DateTime.now().toIso8601String().split('T')[0],
              });
            },
            child: Text('💀 Muerte', style: TextStyle(color: Colors.red.shade700, fontSize: 18)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _updateAnimal(animalId, {
                'status': 'Vendido',
                'removal_date': DateTime.now().toIso8601String().split('T')[0],
              });
            },
            child: Text('💰 Vendido', style: TextStyle(color: Colors.blue.shade700, fontSize: 18)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar', style: TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mis Animales'),
          backgroundColor: Colors.green.shade700,
          foregroundColor: Colors.white,
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'ACTIVOS', icon: Icon(Icons.check_circle)),
              Tab(text: 'HISTORIAL', icon: Icon(Icons.history)),
            ],
            labelStyle: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              children: [
                _buildAnimalList("Activo"),
                _buildAnimalList("Inactivo"),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddAnimalPage()),
          );
          if (result == true) {
            fetchAnimals();
          }
        },
        label: const Text('REGISTRAR NUEVO', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
        icon: const Icon(Icons.add, size: 40, color: Colors.white),
        backgroundColor: Colors.green.shade800,
      ),
      ),

    );
  }

  Widget _buildAnimalList(String filterType) {
    final filtered = filterType == "Activo" 
        ? animals.where((a) => a['status'] == 'Activo').toList()
        : animals.where((a) => a['status'] != 'Activo').toList();

    if (filtered.isEmpty) {
      return Center(
        child: Text(
          filterType == "Activo" ? "No hay animales activos" : "No hay historial de bajas",
          style: const TextStyle(fontSize: 22, color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final animal = filtered[index];
        final category = animal['category'] ?? 'Ternera';
        final transitions = _getTransitionOptions(category);
        final isInactive = animal['status'] != 'Activo';

        return InkWell(
          onTap: () async {
            final result = await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => AnimalDetailPage(animal: animal)),
            );
            if (result == true) fetchAnimals();
          },
          child: Card(
            elevation: 4,
            margin: const EdgeInsets.only(bottom: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: _getCategoryColor(category).withOpacity(0.15),
                        image: (animal['image_path'] != null && animal['image_path'].toString().isNotEmpty)
                            ? DecorationImage(
                                image: NetworkImage('$apiBaseUrl/${animal['image_path']}'),
                                fit: BoxFit.contain,
                              )
                            : null,
                      ),
                      child: (animal['image_path'] == null || animal['image_path'].toString().isEmpty)
                          ? Center(child: FaIcon(FontAwesomeIcons.cow, size: 28, color: _getCategoryColor(category)))
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                animal['name'] ?? 'Sin nombre',
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isInactive ? Colors.grey : _getCategoryColor(category),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                isInactive ? animal['status'].toString().toUpperCase() : category.toUpperCase(),
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Chapeta: ${animal['tag_id']}  •  Raza: ${animal['breed'] ?? 'N/A'}",
                          style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
                        ),
                        if (isInactive)
                          Text(
                            "Fecha de baja: ${animal['removal_date'] ?? 'N/A'}",
                            style: const TextStyle(fontSize: 14, color: Colors.red, fontWeight: FontWeight.bold),
                          )
                        else ...[
                          Text(
                            "Nacido: ${animal['birth_date'] ?? 'N/A'}  •  Sexo: ${animal['gender'] ?? 'N/A'}",
                            style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            "ESTADO: ${(animal['pregnancy_status'] ?? 'Sin cargar').toUpperCase()}${animal['pregnancy_status'] == 'Cargada' ? ' - F. PARTO: ${animal['estimated_birth_date']}' : ''}",
                            style: const TextStyle(fontSize: 13, color: Colors.red, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!isInactive)
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, size: 28),
                      onSelected: (val) {
                        if (val == 'ELIMINAR_ANIMAL') {
                          _deleteAnimal(animal['id']);
                        } else if (val == 'BAJA') {
                          _showRemovalDialog(animal['id'], animal['name'] ?? 'Animal');
                        } else if (val == 'FOTO') {
                          _pickAndUploadImage(animal['id']);
                        } else {
                          _updateAnimal(animal['id'], {'category': val});
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'ELIMINAR_ANIMAL',
                          child: Row(
                            children: [
                              Icon(Icons.delete_forever, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Eliminar Animal', style: TextStyle(fontSize: 16, color: Colors.red)),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        const PopupMenuItem(
                          value: 'FOTO',
                          child: Row(
                            children: [
                              Icon(Icons.camera_alt, color: Colors.blue),
                              SizedBox(width: 8),
                              Text('Subir Foto', style: TextStyle(fontSize: 16, color: Colors.blue)),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        ...transitions.map((t) => PopupMenuItem(
                          value: t,
                          child: Row(
                            children: [
                              Icon(Icons.arrow_upward, color: _getCategoryColor(t)),
                              const SizedBox(width: 8),
                              Text('Pasar a $t', style: const TextStyle(fontSize: 16)),
                            ],
                          ),
                        )),
                        const PopupMenuDivider(),
                        const PopupMenuItem(
                          value: 'BAJA',
                          child: Row(
                            children: [
                              Icon(Icons.remove_circle, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Dar de baja', style: TextStyle(fontSize: 16, color: Colors.red)),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class AddAnimalPage extends StatefulWidget {
  const AddAnimalPage({super.key});

  @override
  State<AddAnimalPage> createState() => _AddAnimalPageState();
}

class _AddAnimalPageState extends State<AddAnimalPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _tagController = TextEditingController();
  final _ageController = TextEditingController();
  String? _selectedBreed;
  DateTime? _selectedDate; // Now optional
  String _gender = 'Hembra';
  String _category = 'Ternera';
  bool _isSaving = false;
  XFile? _imageFile;
  Uint8List? _imageBytes;

  final List<String> _cowBreeds = ['Holstein', 'Jersey', 'Angus', 'Brahman', 'Gyrolando', 'Gyr', 'Simmental', 'Pardo Suizo', 'Normando', 'Cebú', 'Mestizo', 'Otra'];

  Future<void> _saveAnimal() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedBreed == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Por favor seleccione una raza')));
      return;
    }

    setState(() => _isSaving = true);

    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/animals/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'tag_id': _tagController.text,
          'name': _nameController.text,
          'species': 'Bovino',
          'breed': _selectedBreed,
          'birth_date': _selectedDate?.toIso8601String().split('T')[0], // Nullable
          'age': _ageController.text.isNotEmpty ? int.tryParse(_ageController.text) : null,
          'gender': _gender,
          'category': _category,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (mounted) {
          final newAnimal = json.decode(response.body);
          if (_imageFile != null) {
            await _uploadImage(newAnimal['id']);
          }
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('¡Animal guardado con éxito!')),
          );
          Navigator.pop(context, true);
        }
      } else {
        throw Exception('Error al guardar');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error: No se pudo conectar con el servidor')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _uploadImage(int animalId) async {
    try {
      final bytes = await _imageFile!.readAsBytes();
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$apiBaseUrl/animals/$animalId/image'),
      );
      
      request.files.add(http.MultipartFile.fromBytes(
        'file', 
        bytes, 
        filename: _imageFile!.name
      ));

      await request.send();
    } catch (e) {
      debugPrint("Error subiendo imagen: $e");
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    
    // Mostrar diálogo de selección
    final ImageSource? source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Seleccionar fuente'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('¿Desde dónde desea obtener la foto?'),
            if (kIsWeb) ...[
              const SizedBox(height: 10),
              Text(
                'Nota: En computadoras (Edge/Chrome), la opción de cámara puede abrir el explorador de archivos.',
                style: TextStyle(fontSize: 12, color: Colors.orange.shade800, fontStyle: FontStyle.italic),
              ),
            ],
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(context, ImageSource.camera),
            icon: const Icon(Icons.camera_alt),
            label: const Text('Cámara'),
          ),
          TextButton.icon(
            onPressed: () => Navigator.pop(context, ImageSource.gallery),
            icon: const Icon(Icons.photo_library),
            label: const Text('Galería'),
          ),
        ],
      ),
    );

    if (source == null) return;

    final XFile? image = await picker.pickImage(source: source);
    if (image != null) {
      final bytes = await image.readAsBytes();
      setState(() {
        _imageFile = image;
        _imageBytes = bytes;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nuevo Animal'),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Datos de la vaca/toro:', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              Center(
                child: GestureDetector(
                  onTap: _pickImage,
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.green.shade700, width: 2),
                    ),
                    child: _imageBytes == null
                        ? Icon(Icons.camera_alt, size: 60, color: Colors.green.shade700)
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Image.memory(_imageBytes!, fit: BoxFit.contain),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Center(child: Text('Toca para subir foto', style: TextStyle(fontSize: 16, color: Colors.grey))),
              const SizedBox(height: 20),
              TextFormField(
                controller: _tagController,
                decoration: const InputDecoration(
                  labelText: 'Número de Chapeta (ID)',
                  labelStyle: TextStyle(fontSize: 22),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(fontSize: 22),
                validator: (v) => v!.isEmpty ? 'Por favor ingrese el número' : null,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nombre o Apodo',
                  labelStyle: TextStyle(fontSize: 22),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(fontSize: 22),
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                value: _selectedBreed,
                decoration: const InputDecoration(
                  labelText: 'Raza',
                  labelStyle: TextStyle(fontSize: 22),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(fontSize: 22, color: Colors.black),
                items: _cowBreeds.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                onChanged: (v) => setState(() => _selectedBreed = v),
                validator: (v) => v == null || v.isEmpty ? 'Por favor seleccione la raza' : null,
              ),
              const SizedBox(height: 20),
              const Text('Sexo:', style: TextStyle(fontSize: 20)),
              Row(
                children: [
                  Radio(
                    value: 'Hembra',
                    groupValue: _gender,
                    onChanged: (v) => setState(() => _gender = v.toString()),
                  ),
                  const Text('Hembra', style: TextStyle(fontSize: 20)),
                  const SizedBox(width: 20),
                  Radio(
                    value: 'Macho',
                    groupValue: _gender,
                    onChanged: (v) => setState(() => _gender = v.toString()),
                  ),
                  const Text('Macho', style: TextStyle(fontSize: 20)),
                ],
              ),
              const SizedBox(height: 20),
              const Text('Categoría:', style: TextStyle(fontSize: 20)),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                style: const TextStyle(fontSize: 20, color: Colors.black),
                items: ['Ternera', 'Novilla', 'Vaca', 'Toro'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() => _category = v!),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _ageController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Edad (meses) - Opcional',
                  labelStyle: TextStyle(fontSize: 22),
                  border: OutlineInputBorder(),
                  helperText: 'Útil para animales comprados',
                ),
                style: const TextStyle(fontSize: 22),
              ),
              const SizedBox(height: 20),
              ListTile(
                title: const Text('Fecha de Nacimiento (Opcional):', style: TextStyle(fontSize: 24)),
                subtitle: Text(
                  _selectedDate == null 
                      ? 'NO SELECCIONADA' 
                      : DateFormat("EEEE, d 'de' MMMM 'de' y", 'es_ES').format(_selectedDate!).toUpperCase(),
                  style: TextStyle(
                    fontSize: 22, 
                    fontWeight: FontWeight.bold, 
                    color: _selectedDate == null ? Colors.grey : Colors.green
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_selectedDate != null)
                      IconButton(
                        icon: const Icon(Icons.clear, color: Colors.red, size: 30),
                        onPressed: () => setState(() => _selectedDate = null),
                      ),
                    const Icon(Icons.calendar_today, size: 45, color: Colors.green),
                  ],
                ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    locale: const Locale('es', 'ES'),
                    initialDate: _selectedDate ?? DateTime.now(),
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                    helpText: 'SELECCIONE FECHA',
                    cancelText: 'CANCELAR',
                    confirmText: 'LISTO',
                  );
                  if (picked != null) setState(() => _selectedDate = picked);
                },
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 70,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade800,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: _isSaving ? null : _saveAnimal,
                  child: _isSaving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('GUARDAR ANIMAL', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SalesPage extends StatefulWidget {
  final int? initialIndex;
  const SalesPage({super.key, this.initialIndex});

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  List<dynamic> sales = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchSales();
  }

  Future<void> fetchSales() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/sales/'));
      if (response.statusCode == 200) {
        setState(() {
          sales = json.decode(response.body);
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _deleteSale(int id) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Eliminación'),
        content: const Text('¿Está seguro de que desea eliminar este registro de venta?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCELAR')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ELIMINAR', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      try {
        final response = await http.delete(Uri.parse('$apiBaseUrl/sales/$id'));
        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Venta eliminada')));
          fetchSales();
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al eliminar')));
      }
    }
  }

  void _showSaleDetail(BuildContext context, Map<String, dynamic> item) {
    final double price = (item['price'] ?? 0.0).toDouble();
    final double total = (item['quantity'] * price).toDouble();
    final double paid = (item['paid_amount'] ?? total).toDouble();
    final double balance = total - paid;
    final bool isPending = balance > 0.1;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.receipt_long, color: item['sector'] == 'Ganadería' ? Colors.blue : Colors.green, size: 30),
            const SizedBox(width: 10),
            const Text('Detalle de Venta'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailRow("Tipo", item['type'] ?? "S/N"),
              _detailRow("Sector", item['sector'] ?? "S/N"),
              _detailRow("Fecha", item['date'] ?? "S/N"),
              _detailRow("Cantidad", "${item['quantity']}"),
              _detailRow("Precio Unit.", "\$${price.toStringAsFixed(0)}"),
              const Divider(height: 30),
              Text(
                "INFORMACIÓN DE PAGO", 
                style: TextStyle(
                  fontWeight: FontWeight.bold, 
                  color: item['sector'] == 'Ganadería' ? Colors.blue : Colors.green
                )
              ),
              const SizedBox(height: 10),
              _detailRow("Cliente", item['buyer'] ?? "Particular"),
              _detailRow("Valor Total", "\$${total.toStringAsFixed(0)}", isBold: true),
              _detailRow("Monto Pagado", "\$${paid.toStringAsFixed(0)}"),
              _detailRow(
                "Estado", 
                isPending ? "PENDIENTE DE COBRO" : "TOTALMENTE PAGADO",
                color: isPending ? Colors.red : Colors.green,
                isBold: true,
              ),
              if (isPending) _detailRow("Saldo Pendiente", "\$${balance.toStringAsFixed(0)}", color: Colors.red, isBold: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CERRAR')),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _InvoiceUtility.generateAndPrintInvoice(item, item['type'] ?? "Venta");
            },
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('VER FACTURA'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade700, foregroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text("$label:", style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
          Flexible(
            child: Text(
              value, 
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: color,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSalesList(String sector) {
    final filtered = sales.where((s) => s['sector'] == sector && s['type'] != 'Leche').toList();
    if (filtered.isEmpty) {
      return Center(
        child: Text(
          "No hay ventas en $sector",
          style: const TextStyle(fontSize: 22, color: Colors.grey),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(15),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final sale = filtered[index];
        final double price = (sale['price'] ?? 0.0).toDouble();
        final double total = (sale['quantity'] * price).toDouble();
        final double paid = (sale['paid_amount'] ?? total).toDouble();
        final double balance = total - paid;
        final bool isPending = balance > 0.1;

        return Card(
          elevation: 4,
          margin: const EdgeInsets.only(bottom: 12),
          color: sector == 'Ganadería' ? Colors.blue.shade700 : Colors.green.shade700,
          child: ListTile(
            contentPadding: const EdgeInsets.all(15),
            leading: Icon(
              sector == 'Ganadería' ? Icons.opacity : Icons.grass,
              size: 40,
              color: Colors.white,
            ),
            title: Text(
              sale['buyer'] ?? "PARTICULAR",
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${sale['type'].toUpperCase()} - Cant: ${sale['quantity']}",
                  style: const TextStyle(fontSize: 16, color: Colors.white70),
                ),
                Text(
                  "Fecha: ${sale['date']} - Total: \$${total.toStringAsFixed(0)}",
                  style: const TextStyle(fontSize: 14, color: Colors.white, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: isPending ? Colors.red.shade100 : Colors.green.shade100,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    isPending ? "DEUDA: \$${balance.toStringAsFixed(0)}" : "PAGADO",
                    style: TextStyle(
                      color: isPending ? Colors.red.shade900 : Colors.green.shade900,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            onTap: () => _showSaleDetail(context, sale),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "\$${(sale['quantity'] * sale['price']).toStringAsFixed(0)}",
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: Colors.white),
                  onSelected: (val) async {
                    if (val == 'delete') {
                      _deleteSale(sale['id']);
                    } else if (val == 'edit') {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => AddSalePage(sale: sale)),
                      );
                      if (result == true) fetchSales();
                    } else if (val == 'invoice') {
                      _InvoiceUtility.generateAndPrintInvoice(sale, sale['type'] ?? "Venta");
                    } else if (val == 'whatsapp') {
                      _InvoiceUtility.shareViaWhatsApp(sale, sale['type'] ?? "Venta");
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit), title: Text('Editar'))),
                    const PopupMenuItem(value: 'invoice', child: ListTile(leading: Icon(Icons.picture_as_pdf, color: Colors.blue), title: Text('Factura'))),
                    const PopupMenuItem(value: 'whatsapp', child: ListTile(leading: Icon(Icons.chat_bubble_outline, color: Colors.green), title: Text('WhatsApp'))),
                    const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete, color: Colors.red), title: Text('Eliminar', style: TextStyle(color: Colors.red)))),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialIndex ?? 0,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Ventas e Ingresos'),
          backgroundColor: Colors.blue.shade700,
          foregroundColor: Colors.white,
          bottom: TabBar(
            tabs: [
              Tab(text: 'GANADERÍA', icon: Icon(Icons.pets, size: 30.0, color: Colors.white)),
              Tab(text: 'AGRICULTURA', icon: Icon(Icons.grass, size: 30.0, color: Colors.white)),
            ],
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            labelStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        body: isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildSalesList('Ganadería'),
                  _buildSalesList('Agricultura'),
                ],
              ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            final result = await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AddSalePage()),
            );
            if (result == true) {
              fetchSales();
            }
          },
          label: const Text('REGISTRAR VENTA', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
          icon: const Icon(Icons.add, size: 30, color: Colors.white),
          backgroundColor: Colors.blue.shade800,
        ),
      ),
    );
  }
}

class AddSalePage extends StatefulWidget {
  final Map<String, dynamic>? sale;
  const AddSalePage({super.key, this.sale});

  @override
  State<AddSalePage> createState() => _AddSalePageState();
}

class _AddSalePageState extends State<AddSalePage> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _priceController = TextEditingController();
  final _descController = TextEditingController();
  final _buyerController = TextEditingController();
  final _paidController = TextEditingController();
  String _selectedSector = 'Ganadería';
  String _selectedType = 'Ganado';
  DateTime _selectedDate = DateTime.now();
  bool _isSaving = false;

  final Map<String, List<String>> _typesBySector = {
    'Ganadería': ['Ganado', 'Queso/Derivados', 'Otros'],
    'Agricultura': ['Cosecha', 'Semillas', 'Madera', 'Otros'],
  };

  @override
  void initState() {
    super.initState();
    if (widget.sale != null) {
      _quantityController.text = widget.sale!['quantity'].toString();
      _priceController.text = widget.sale!['price'].toString();
      _descController.text = widget.sale!['description'] ?? '';
      _selectedSector = widget.sale!['sector'];
      _selectedType = widget.sale!['type'];
      _selectedDate = DateTime.parse(widget.sale!['date']);
      _buyerController.text = widget.sale!['buyer'] ?? '';
      _paidController.text = (widget.sale!['paid_amount'] ?? widget.sale!['quantity'] * widget.sale!['price']).toString();
    }
    _fetchAgricultureTypes();
  }

  Future<void> _fetchAgricultureTypes() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/crops/'));
      if (response.statusCode == 200) {
        final List<dynamic> crops = json.decode(response.body);
        setState(() {
          for (var crop in crops) {
            String name = crop['crop_name'];
            if (!_typesBySector['Agricultura']!.contains(name)) {
              _typesBySector['Agricultura']!.add(name);
            }
          }
        });
      }
    } catch (e) {
      debugPrint("Error fetching crops: $e");
    }
  }

  Future<void> _saveSale() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final url = widget.sale == null 
        ? '$apiBaseUrl/sales/' 
        : '$apiBaseUrl/sales/${widget.sale!['id']}';
      
      final method = widget.sale == null ? http.post : http.patch;

      final response = await method(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'date': _selectedDate.toIso8601String().split('T')[0],
          'type': _selectedType,
          'quantity': double.parse(_quantityController.text),
          'price': double.parse(_priceController.text),
          'sector': _selectedSector,
          'description': _descController.text.isEmpty ? 'Venta de $_selectedType' : _descController.text,
          'buyer': _buyerController.text,
          'paid_amount': double.tryParse(_paidController.text) ?? (double.parse(_quantityController.text) * double.parse(_priceController.text)),
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(widget.sale == null ? '¡Venta registrada!' : '¡Venta actualizada!')),
          );
          Navigator.pop(context, true);
        }
      } else {
        throw Exception('Error al guardar');
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text(widget.sale == null ? 'Registrar Venta' : 'Editar Venta'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              height: 100,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.blue.shade700,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: const Column(
                children: [
                  FaIcon(FontAwesomeIcons.fileInvoiceDollar, size: 40, color: Colors.white70),
                  SizedBox(height: 5),
                  Text('Complete los datos de la transacción', style: TextStyle(color: Colors.white70)),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -20),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Card(
                  elevation: 8,
                  shadowColor: Colors.black26,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.all(25),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: Colors.blue.shade700, borderRadius: BorderRadius.circular(8)),
                            child: const Text('SECTOR', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            value: _selectedSector,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.category, color: Colors.blue),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                            items: ['Ganadería', 'Agricultura'].map((s) {
                              return DropdownMenuItem<String>(value: s, child: Text(s));
                            }).toList(),
                            onChanged: (v) {
                              setState(() {
                                _selectedSector = v!;
                                _selectedType = _typesBySector[_selectedSector]![0];
                              });
                            },
                          ),
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: Colors.blue.shade700, borderRadius: BorderRadius.circular(8)),
                            child: const Text('TIPO DE VENTA', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            value: _selectedType,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.sell, color: Colors.blue),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                            items: _typesBySector[_selectedSector]!.map((t) {
                              return DropdownMenuItem<String>(value: t, child: Text(t));
                            }).toList(),
                            onChanged: (v) => setState(() => _selectedType = v!),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: Colors.blue.shade700, borderRadius: BorderRadius.circular(8)),
                            child: const Text('CANTIDAD', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _quantityController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                            decoration: InputDecoration(
                              hintText: '0.0',
                              prefixIcon: const Icon(Icons.numbers, color: Colors.blue),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                            validator: (v) => v!.isEmpty ? 'Requerido' : null,
                          ),
                          const SizedBox(height: 20),
                          const Text('PRECIO UNITARIO', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.blueGrey)),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _priceController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green),
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.attach_money, color: Colors.green),
                              prefixText: r'$ ',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                            validator: (v) => v!.isEmpty ? 'Requerido' : null,
                          ),
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: Colors.blue.shade700, borderRadius: BorderRadius.circular(8)),
                            child: const Text('COMPRADOR (CLIENTE)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _buyerController,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.person, color: Colors.blue),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: Colors.blue.shade700, borderRadius: BorderRadius.circular(8)),
                            child: const Text('MONTO PAGADO (ABONO)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _paidController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.payments, color: Colors.green),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                              hintText: 'Deje vacío si pagó todo',
                            ),
                          ),
                          const SizedBox(height: 20),
                          InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                locale: const Locale('es', 'ES'),
                                initialDate: _selectedDate,
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now(),
                              );
                              if (picked != null) setState(() => _selectedDate = picked);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(12),
                                color: Colors.grey.shade50,
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_today, color: Colors.blue),
                                  const SizedBox(width: 15),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(color: Colors.blue.shade700, borderRadius: BorderRadius.circular(4)),
                                        child: const Text('FECHA', style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
                                      ),
                                      Text(
                                        DateFormat("d 'de' MMMM, y", 'es_ES').format(_selectedDate),
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 30),
                          SizedBox(
                            width: double.infinity,
                            height: 60,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue.shade800,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                elevation: 4,
                              ),
                              onPressed: _isSaving ? null : _saveSale,
                              child: _isSaving
                                  ? const CircularProgressIndicator(color: Colors.white)
                                  : Text(widget.sale == null ? 'REGISTRAR VENTA' : 'GUARDAR CAMBIOS', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MilkSalesPage extends StatefulWidget {
  const MilkSalesPage({super.key});

  @override
  State<MilkSalesPage> createState() => _MilkSalesPageState();
}

class _MilkSalesPageState extends State<MilkSalesPage> {
  List<dynamic> milkSales = [];
  bool isLoading = true;

  void _showMilkSaleDetail(BuildContext context, Map<String, dynamic> item) {
    final double price = (item['price'] ?? 0.0).toDouble();
    final double total = (item['quantity'] * price).toDouble();
    final double paid = (item['paid_amount'] ?? total).toDouble();
    final double balance = total - paid;
    final bool isPending = balance > 0.1;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.opacity, color: Colors.blue, size: 30),
            const SizedBox(width: 10),
            const Text('Detalle de Venta Leche'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailRow("Producto", "Leche Fresca"),
              _detailRow("Fecha", item['date']),
              _detailRow("Cantidad", "${item['quantity']} Litros"),
              _detailRow("Precio/L", "\$${price.toStringAsFixed(0)}"),
              const Divider(height: 30),
              const Text("INFORMACIÓN DE PAGO", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
              const SizedBox(height: 10),
              _detailRow("Comprador", item['buyer'] ?? "Particular"),
              _detailRow("Valor Total", "\$${total.toStringAsFixed(0)}", isBold: true),
              _detailRow("Monto Pagado", "\$${paid.toStringAsFixed(0)}"),
              _detailRow(
                "Estado", 
                isPending ? "PENDIENTE DE COBRO" : "TOTALMENTE PAGADO",
                color: isPending ? Colors.red : Colors.green,
                isBold: true,
              ),
              if (isPending) _detailRow("Saldo Pendiente", "\$${balance.toStringAsFixed(0)}", color: Colors.red, isBold: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CERRAR')),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _InvoiceUtility.generateAndPrintInvoice(item, "Venta de Leche");
            },
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('VER FACTURA'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade700, foregroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text("$label:", style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
          Flexible(
            child: Text(
              value, 
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: color,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    fetchMilkSales();
  }

  Future<void> fetchMilkSales() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/sales/'));
      if (response.statusCode == 200) {
        final List<dynamic> allSales = json.decode(response.body);
        setState(() {
          milkSales = allSales.where((s) => s['type'] == 'Leche').toList();
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _deleteMilkSale(int id) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Eliminación'),
        content: const Text('¿Está seguro de que desea eliminar este registro de leche?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCELAR')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ELIMINAR', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      try {
        final response = await http.delete(Uri.parse('$apiBaseUrl/sales/$id'));
        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registro de leche eliminado')));
          fetchMilkSales();
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al eliminar')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Venta de Leche'),
        backgroundColor: Colors.blue.shade800,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : milkSales.isEmpty
              ? const Center(child: Text("No hay registros de leche", style: TextStyle(fontSize: 22, color: Colors.grey)))
              : ListView.builder(
                  padding: const EdgeInsets.all(15),
                  itemCount: milkSales.length,
                  itemBuilder: (context, index) {
                    final sale = milkSales[index];
                    final double price = (sale['price'] ?? 0.0).toDouble();
                    final double total = (sale['quantity'] * price).toDouble();
                    final double paid = (sale['paid_amount'] ?? total).toDouble();
                    final bool isPending = (total - paid) > 0.1;

                    return Card(
                      elevation: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                        leading: CircleAvatar(
                          backgroundColor: Colors.blue.shade100,
                          radius: 25,
                          child: const Icon(Icons.opacity, color: Colors.blue, size: 30),
                        ),
                        title: Text(sale['buyer'] ?? "PARTICULAR", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("${sale['quantity']} Litros - Leche Fresca", style: const TextStyle(fontSize: 14)),
                            Text("Fecha: ${sale['date']}", style: const TextStyle(fontSize: 14)),
                            Row(
                              children: [
                                Text("Total: \$${total.toStringAsFixed(0)}", style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isPending ? Colors.red.shade100 : Colors.green.shade100,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    isPending ? "PENDIENTE" : "PAGADO",
                                    style: TextStyle(
                                      color: isPending ? Colors.red.shade900 : Colors.green.shade900,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        onTap: () => _showMilkSaleDetail(context, sale),
                        trailing: PopupMenuButton<String>(
                          onSelected: (val) async {
                            if (val == 'delete') {
                              _deleteMilkSale(sale['id']);
                            } else if (val == 'edit') {
                              final result = await Navigator.push(
                                context,
                                MaterialPageRoute(builder: (context) => AddMilkSalePage(sale: sale)),
                              );
                              if (result == true) fetchMilkSales();
                            } else if (val == 'invoice') {
                              _InvoiceUtility.generateAndPrintInvoice(sale, "Venta de Leche");
                            } else if (val == 'whatsapp') {
                              _InvoiceUtility.shareViaWhatsApp(sale, "Venta de Leche");
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit), title: Text('Editar'))),
                            const PopupMenuItem(value: 'invoice', child: ListTile(leading: Icon(Icons.picture_as_pdf, color: Colors.blue), title: Text('Factura'))),
                            const PopupMenuItem(value: 'whatsapp', child: ListTile(leading: Icon(Icons.chat_bubble_outline, color: Colors.green), title: Text('WhatsApp'))),
                            const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete, color: Colors.red), title: Text('Eliminar', style: TextStyle(color: Colors.red)))),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddMilkSalePage()),
          );
          if (result == true) fetchMilkSales();
        },
        backgroundColor: Colors.blue.shade800,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('REGISTRAR LECHE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
      ),
    );
  }
}

class AddMilkSalePage extends StatefulWidget {
  final Map<String, dynamic>? sale;
  const AddMilkSalePage({super.key, this.sale});

  @override
  State<AddMilkSalePage> createState() => _AddMilkSalePageState();
}

class _AddMilkSalePageState extends State<AddMilkSalePage> {
  final _formKey = GlobalKey<FormState>();
  final _litersController = TextEditingController();
  final _priceController = TextEditingController();
  final _buyerController = TextEditingController();
  final _paidController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.sale != null) {
      _litersController.text = widget.sale!['quantity'].toString();
      _priceController.text = widget.sale!['price'].toString();
      _buyerController.text = widget.sale!['buyer'] ?? '';
      _selectedDate = DateTime.parse(widget.sale!['date']);
      _paidController.text = (widget.sale!['paid_amount'] ?? widget.sale!['quantity'] * widget.sale!['price']).toString();
    }
  }


  Future<void> _saveMilkSale() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final url = widget.sale == null 
        ? '$apiBaseUrl/sales/' 
        : '$apiBaseUrl/sales/${widget.sale!['id']}';
      
      final method = widget.sale == null ? http.post : http.patch;

      final response = await method(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'date': _selectedDate.toIso8601String().split('T')[0],
          'type': 'Leche',
          'quantity': double.parse(_litersController.text),
          'price': double.parse(_priceController.text),
          'buyer': _buyerController.text,
          'sector': 'Ganadería',
          'description': 'Producción de leche diaria',
          'paid_amount': double.tryParse(_paidController.text) ?? (double.parse(_litersController.text) * double.parse(_priceController.text)),
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(widget.sale == null ? '¡Venta de leche registrada!' : '¡Registro actualizado!')),
          );
          Navigator.pop(context, true);
        }
      } else {
        throw Exception('Error al guardar');
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Registrar Producción'),
        backgroundColor: Colors.blue.shade800,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              height: 100,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.blue.shade800,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: const Column(
                children: [
                  FaIcon(FontAwesomeIcons.cow, size: 40, color: Colors.white70),
                  SizedBox(height: 5),
                  Text('Registro diario de producción de leche', style: TextStyle(color: Colors.white70)),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -20),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Card(
                  elevation: 8,
                  shadowColor: Colors.black26,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.all(25),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: Colors.blue.shade700, borderRadius: BorderRadius.circular(8)),
                            child: const Text('COMPRADOR', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _buyerController,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            decoration: InputDecoration(
                              hintText: 'Nombre del comprador',
                              prefixIcon: const Icon(Icons.person, color: Colors.blue),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                            validator: (v) => v!.isEmpty ? 'Requerido' : null,
                          ),
                          const SizedBox(height: 25),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: Colors.blue.shade700, borderRadius: BorderRadius.circular(8)),
                            child: const Text('LITROS VENDIDOS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _litersController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.blue),
                            decoration: InputDecoration(
                              hintText: '0.0',
                              prefixIcon: Container(
                                padding: const EdgeInsets.all(12),
                                child: const FaIcon(FontAwesomeIcons.droplet, color: Colors.blue, size: 20),
                              ),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                            validator: (v) => v!.isEmpty ? 'Requerido' : null,
                          ),
                          const SizedBox(height: 25),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: Colors.blue.shade700, borderRadius: BorderRadius.circular(8)),
                            child: const Text('PRECIO POR LITRO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _priceController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.green),
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.attach_money, color: Colors.green),
                              prefixText: r'$ ',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                            validator: (v) => v!.isEmpty ? 'Requerido' : null,
                          ),
                          const SizedBox(height: 25),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: Colors.blue.shade700, borderRadius: BorderRadius.circular(8)),
                            child: const Text('MONTO PAGADO (ABONO)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _paidController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.payments, color: Colors.green),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                              hintText: 'Deje vacío si pagó todo',
                            ),
                          ),
                          const SizedBox(height: 25),
                          InkWell(
                            onTap: () async {
                              final p = await showDatePicker(
                                context: context,
                                locale: const Locale('es', 'ES'),
                                initialDate: _selectedDate,
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now(),
                              );
                              if (p != null) setState(() => _selectedDate = p);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(12),
                                color: Colors.grey.shade50,
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_today, color: Colors.blue),
                                  const SizedBox(width: 15),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(color: Colors.blue.shade700, borderRadius: BorderRadius.circular(4)),
                                        child: const Text('FECHA', style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
                                      ),
                                      Text(
                                        DateFormat("d 'de' MMMM, y", 'es_ES').format(_selectedDate),
                                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 40),
                          SizedBox(
                            width: double.infinity,
                            height: 65,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue.shade800,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                elevation: 4,
                              ),
                              onPressed: _isSaving ? null : _saveMilkSale,
                              child: _isSaving
                                  ? const CircularProgressIndicator(color: Colors.white)
                                  : const Text('GUARDAR REGISTRO', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PredictionsPage extends StatefulWidget {
  const PredictionsPage({super.key});

  @override
  State<PredictionsPage> createState() => _PredictionsPageState();
}

class _PredictionsPageState extends State<PredictionsPage> {
  double prediction = 0.0;
  String message = "Cargando...";
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchPrediction();
  }

  Future<void> fetchPrediction() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/predictions/milk'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          prediction = data['prediction'].toDouble();
          message = data['message'];
          isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          message = "Error al conectar con el servidor";
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Predicciones Inteligentes'),
        backgroundColor: Colors.orange.shade800,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(25.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.auto_awesome, size: 100, color: Colors.orange),
                    const SizedBox(height: 30),
                    const Text(
                      'PRODUCCIÓN ESTIMADA PARA MAÑANA:',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(30),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.orange, width: 3),
                      ),
                      child: Column(
                        children: [
                          Text(
                            '$prediction',
                            style: const TextStyle(fontSize: 80, fontWeight: FontWeight.bold, color: Colors.orange),
                          ),
                          const Text(
                            'LITROS',
                            style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 40),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 24, fontStyle: FontStyle.italic),
                    ),
                    const SizedBox(height: 50),
                    const Card(
                      color: Colors.blueAccent,
                      child: Padding(
                        padding: EdgeInsets.all(20.0),
                        child: Row(
                          children: [
                            Icon(Icons.lightbulb, color: Colors.white, size: 40),
                            SizedBox(width: 15),
                            Expanded(
                              child: Text(
                                'Consejo: Prepare suficientes recipientes basados en esta estimación.',
                                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class VaccinesPage extends StatefulWidget {
  const VaccinesPage({super.key});

  @override
  State<VaccinesPage> createState() => _VaccinesPageState();
}

class _VaccinesPageState extends State<VaccinesPage> {
  List<dynamic> vaccines = [];
  Map<int, String> animalNames = {}; // id -> name
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => isLoading = true);
    try {
      final vaccRes = await http.get(Uri.parse('$apiBaseUrl/vaccinations/'));
      final animRes = await http.get(Uri.parse('$apiBaseUrl/animals/'));
      if (mounted) {
        setState(() {
          if (vaccRes.statusCode == 200) vaccines = json.decode(vaccRes.body);
          if (animRes.statusCode == 200) {
            final animals = json.decode(animRes.body) as List;
            animalNames = {for (var a in animals) a['id'] as int: "${a['name']} (${a['tag_id'] ?? ''})"};
          }
          isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // Agrupa vacunas por treatment_name + date. Devuelve lista de grupos.
  List<Map<String, dynamic>> _groupVaccines() {
    final Map<String, Map<String, dynamic>> grouped = {};
    for (final v in vaccines) {
      final key = '${v['treatment_name'] ?? v['vaccine_name']}_${v['date']}_${v['record_type']}';
      if (!grouped.containsKey(key)) {
        grouped[key] = {
          'treatment_name': v['treatment_name'] ?? v['vaccine_name'] ?? 'Tratamiento',
          'record_type': v['record_type'] ?? 'Vacuna',
          'date': v['date'],
          'cost': v['cost'],
          'records': [v],
        };
      } else {
        (grouped[key]!['records'] as List).add(v);
      }
    }
    return grouped.values.toList();
  }

  Future<void> _deleteVaccination(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar registro?'),
        content: const Text('Esta acción eliminará este registro permanentemente.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        final res = await http.delete(Uri.parse('$apiBaseUrl/vaccinations/$id'));
        if (res.statusCode == 200 || res.statusCode == 204) {
          _loadData();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Registro eliminado'), backgroundColor: Colors.green),
            );
          }
        }
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groupVaccines();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Salud y Vacunas'),
        backgroundColor: Colors.red.shade700,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : groups.isEmpty
            ? const Center(child: Text('No hay registros de salud.', style: TextStyle(fontSize: 20)))
            : Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(15.0),
                    child: Text(
                      'Historial de Vacunación:',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      itemCount: groups.length,
                      itemBuilder: (context, index) {
                        final g = groups[index];
                        final records = g['records'] as List;
                        IconData icon = Icons.vaccines;
                        Color iconColor = Colors.red.shade700;
                        if (g['record_type'] == 'Desparasitante') {
                          icon = Icons.bug_report;
                          iconColor = Colors.green;
                        } else if (g['record_type'] == 'Medicamento') {
                          icon = Icons.medication;
                          iconColor = Colors.orange;
                        }

                        // Lista de nombres de animales en este grupo
                        final animalList = records.map((r) {
                          final aid = r['animal_id'] as int?;
                          return aid != null ? (animalNames[aid] ?? 'Animal #$aid') : 'Desconocido';
                        }).toList();

                        return Card(
                          elevation: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {},
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: iconColor.withOpacity(0.1),
                                        child: Icon(icon, color: iconColor),
                                      ),
                                      const SizedBox(width: 15),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              g['treatment_name'].toUpperCase(),
                                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                            ),
                                            Text(
                                              "${g['record_type']} · ${g['date']} · \$${g['cost']}",
                                              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                                            ),
                                          ],
                                        ),
                                      ),
                                      PopupMenuButton<String>(
                                        onSelected: (val) async {
                                          if (val == 'delete') {
                                            for (var r in records) {
                                              _deleteVaccination(r['id']);
                                            }
                                          } else if (val == 'edit') {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => AddVaccinePage(vaccination: records.first),
                                              ),
                                            ).then((_) => _loadData());
                                          }
                                        },
                                        itemBuilder: (context) => [
                                          const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit), title: Text('Editar'))),
                                          const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete, color: Colors.red), title: Text('Eliminar', style: TextStyle(color: Colors.red)))),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  const Divider(),
                                  Text(
                                    records.length == 1 ? 'Animal tratado:' : 'Animales tratados (${records.length}):',
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                  ),
                                  const SizedBox(height: 6),
                                  ...List.generate(records.length, (i) {
                                    final r = records[i];
                                    final name = animalList[i];
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 3),
                                      child: Row(
                                        children: [
                                          const FaIcon(FontAwesomeIcons.cow, size: 16, color: Colors.teal),
                                          const SizedBox(width: 6),
                                          Expanded(child: Text(name, style: const TextStyle(fontSize: 15))),
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                            onPressed: () => _deleteVaccination(r['id']),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddVaccinePage()),
          );
          if (result == true) _loadData();
        },
        label: const Text('REGISTRAR VACUNA', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
        icon: const Icon(Icons.add, size: 40, color: Colors.white),
        backgroundColor: Colors.red.shade800,
      ),
    );
  }
}

class AddVaccinePage extends StatefulWidget {
  final Map<String, dynamic>? vaccination;
  const AddVaccinePage({super.key, this.vaccination});

  @override
  State<AddVaccinePage> createState() => _AddVaccinePageState();
}

class _AddVaccinePageState extends State<AddVaccinePage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _costController = TextEditingController(text: "0");
  List<int> _selectedAnimalIds = [];
  List<dynamic> _animals = [];
  DateTime _selectedDate = DateTime.now();
  DateTime? _nextDueDate;
  String _selectedType = 'Vacuna';
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.vaccination != null) {
      _selectedAnimalIds = [widget.vaccination!['animal_id']];
      _selectedType = widget.vaccination!['record_type'];
      _nameController.text = widget.vaccination!['treatment_name'];
      _costController.text = widget.vaccination!['cost'].toString();
      _selectedDate = DateTime.parse(widget.vaccination!['date']);
      if (widget.vaccination!['next_due_date'] != null) {
        _nextDueDate = DateTime.parse(widget.vaccination!['next_due_date']);
      }
    }
    _fetchAnimals();
  }

  Future<void> _fetchAnimals() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/animals/'));
      if (response.statusCode == 200) {
        setState(() => _animals = json.decode(response.body));
      }
    } catch (_) {}
  }

  Future<void> _saveVaccine() async {
    if (!_formKey.currentState!.validate() || _selectedAnimalIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor complete todos los datos e indique los animales')),
      );
      return;
    }
    setState(() => _isSaving = true);

    try {
      http.Response response;
      if (widget.vaccination == null) {
        response = await http.post(
          Uri.parse('$apiBaseUrl/vaccinations/bulk'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'animal_ids': _selectedAnimalIds,
            'record_type': _selectedType,
            'treatment_name': _nameController.text,
            'date': _selectedDate.toIso8601String().split('T')[0],
            'next_due_date': _nextDueDate?.toIso8601String().split('T')[0],
            'cost': double.parse(_costController.text),
            'observation': 'Registro de jornada sanitaria masiva',
          }),
        );
      } else {
        response = await http.patch(
          Uri.parse('$apiBaseUrl/vaccinations/${widget.vaccination!['id']}'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'animal_id': _selectedAnimalIds.first,
            'record_type': _selectedType,
            'treatment_name': _nameController.text,
            'date': _selectedDate.toIso8601String().split('T')[0],
            'next_due_date': _nextDueDate?.toIso8601String().split('T')[0],
            'cost': double.parse(_costController.text),
            'observation': 'Registro actualizado',
          }),
        );
      }

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('¡Operación exitosa!')));
          Navigator.pop(context, true);
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al conectar con servidor')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showAnimalSelectorList() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return FractionallySizedBox(
              heightFactor: 0.8,
              child: Column(
                children: [
                  AppBar(
                    title: const Text('Jornada: Seleccionar Animales', style: TextStyle(fontSize: 20)),
                    automaticallyImplyLeading: false,
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                    actions: [
                      IconButton(icon: const Icon(Icons.check_circle, size: 30), onPressed: () {
                        Navigator.pop(ctx);
                        setState((){}); // refrescar vista principal
                      }),
                      const SizedBox(width: 10),
                    ]
                  ),
                  if (widget.vaccination == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${_selectedAnimalIds.length} bovinos seleccionados', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.black87)),
                          ElevatedButton.icon(
                            onPressed: () {
                              setModalState(() {
                                if (_selectedAnimalIds.length == _animals.length) {
                                  _selectedAnimalIds.clear(); // Deseleccionar todos
                                } else {
                                  _selectedAnimalIds = _animals.map<int>((a) => a['id'] as int).toList(); // Elegir todos
                                }
                              });
                            },
                            icon: Icon(_selectedAnimalIds.length == _animals.length ? Icons.clear_all : Icons.playlist_add_check),
                            label: Text(_selectedAnimalIds.length == _animals.length ? 'QUITAR TODOS' : 'TODOS'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: _animals.length,
                      itemBuilder: (context, index) {
                        final a = _animals[index];
                        final id = a['id'] as int;
                        final isSelected = _selectedAnimalIds.contains(id);
                        return CheckboxListTile(
                          title: Text("${a['name']} (${a['tag_id']})", style: const TextStyle(fontSize: 22)),
                          value: isSelected,
                          onChanged: (bool? val) {
                            setModalState(() {
                              if (val == true) {
                                if (widget.vaccination != null) {
                                  _selectedAnimalIds.clear(); // En "Editar", forzamos único
                                }
                                _selectedAnimalIds.add(id);
                              } else {
                                _selectedAnimalIds.remove(id);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          }
        );
      }
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.vaccination == null ? 'Registrar Vacuna Múltiple' : 'Editar Vacuna'),
        backgroundColor: Colors.red.shade700,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('¿Quíenes recibieron el tratamiento?', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              InkWell(
                onTap: _showAnimalSelectorList,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade600),
                    borderRadius: BorderRadius.circular(5),
                    color: Colors.white,
                  ),
                  child: Row(
                    children: [
                      const FaIcon(FontAwesomeIcons.cow, color: Colors.red, size: 26),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Text(
                          _selectedAnimalIds.isEmpty 
                            ? 'Toque aquí para seleccionar' 
                            : '${_selectedAnimalIds.length} Animal(es) seleccionado(s)',
                          style: TextStyle(
                            fontSize: 22, 
                            fontWeight: FontWeight.bold, 
                            color: _selectedAnimalIds.isEmpty ? Colors.grey : Colors.green.shade700
                          ),
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down, size: 30),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 30),
              const Text('Tipo de Registro:', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                value: _selectedType,
                items: ['Vacuna', 'Desparasitante', 'Medicamento'].map((t) {
                  return DropdownMenuItem<String>(value: t, child: Text(t, style: const TextStyle(fontSize: 22)));
                }).toList(),
                onChanged: (v) => setState(() => _selectedType = v!),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.all(20),
                ),
              ),
              const SizedBox(height: 30),
              const Text('Nombre del Producto (Vacuna/Med.):', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              TextFormField(
                controller: _nameController,
                style: const TextStyle(fontSize: 24),
                decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Ej: Triple, Glosix, etc.'),
                validator: (v) => v!.isEmpty ? 'Ingrese el nombre' : null,
              ),
              const SizedBox(height: 30),
              const Text('Costo de la vacuna (Opcional):', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              TextFormField(
                controller: _costController,
                keyboardType: TextInputType.number,
                style: const TextStyle(fontSize: 24),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  prefixText: '\$',
                  hintText: '0',
                ),
              ),
              const SizedBox(height: 30),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fecha de Aplicación:', style: TextStyle(fontSize: 26)),
                subtitle: Text(
                  DateFormat("EEEE, d 'de' MMMM 'de' y", 'es_ES').format(_selectedDate).toUpperCase(),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.red),
                ),
                trailing: const Icon(Icons.calendar_month, size: 60, color: Colors.red),
                onTap: () async {
                  final p = await showDatePicker(
                    context: context,
                    locale: const Locale('es', 'ES'),
                    initialDate: _selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                    helpText: 'DÍA DE VACUNA',
                    cancelText: 'VOLVER',
                    confirmText: 'LISTO',
                  );
                  if (p != null) setState(() => _selectedDate = p);
                },
              ),
              const SizedBox(height: 30),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Próxima Dosis / Refuerzo (Opcional):', style: TextStyle(fontSize: 26)),
                subtitle: Text(
                  _nextDueDate == null ? 'NO PROGRAMADO' : DateFormat("EEEE, d 'de' MMMM 'de' y", 'es_ES').format(_nextDueDate!).toUpperCase(),
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: _nextDueDate == null ? Colors.grey : Colors.orange),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_nextDueDate != null)
                      IconButton(
                        icon: const Icon(Icons.clear, color: Colors.red, size: 35),
                        onPressed: () => setState(() => _nextDueDate = null),
                      ),
                    const Icon(Icons.notifications_active, size: 60, color: Colors.orange),
                  ],
                ),
                onTap: () async {
                  final p = await showDatePicker(
                    context: context,
                    locale: const Locale('es', 'ES'),
                    initialDate: _nextDueDate ?? DateTime.now().add(const Duration(days: 30)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2030),
                  );
                  if (p != null) setState(() => _nextDueDate = p);
                },
              ),
              const SizedBox(height: 50),
              SizedBox(
                width: double.infinity,
                height: 80,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade800,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: _isSaving ? null : _saveVaccine,
                  child: _isSaving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('GUARDAR REGISTRO', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({super.key});

  @override
  State<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends State<ExpensesPage> {
  List<dynamic> expenses = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchExpenses();
  }

  Future<void> fetchExpenses() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/expenses/'));
      if (response.statusCode == 200) {
        setState(() {
          expenses = json.decode(response.body);
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _deleteExpense(int id) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Eliminación'),
        content: const Text('¿Está seguro de que desea eliminar este gasto?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCELAR')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ELIMINAR', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      try {
        final response = await http.delete(Uri.parse('$apiBaseUrl/expenses/$id'));
        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gasto eliminado')));
          fetchExpenses();
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al eliminar')));
      }
    }
  }

  Widget _buildExpenseList(String sector) {
    final filtered = expenses.where((e) => e['sector'] == sector).toList();
    if (filtered.isEmpty) {
      return Center(
        child: Text(
          "No hay gastos en $sector",
          style: const TextStyle(fontSize: 22, color: Colors.grey),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(15),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final ex = filtered[index];
        return Card(
          elevation: 4,
          margin: const EdgeInsets.only(bottom: 12),
          color: const Color(0xFF7B1FA2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          child: ListTile(
            contentPadding: const EdgeInsets.all(15),
            leading: CircleAvatar(
              radius: 28,
              backgroundColor: Colors.white.withOpacity(0.2),
              child: const FaIcon(FontAwesomeIcons.moneyBillWave, size: 28, color: Colors.white),
            ),
            title: Text(
              ex['category'].toUpperCase(),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            subtitle: Text(
              "Monto: \$${(ex['amount'] ?? 0).toDouble().toStringAsFixed(0)}\nFecha: ${ex['date']}",
              style: TextStyle(fontSize: 18, color: Colors.white.withOpacity(0.9)),
            ),
            trailing: PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: Colors.white, size: 30),
              onSelected: (val) async {
                if (val == 'delete') {
                  _deleteExpense(ex['id']);
                } else if (val == 'edit') {
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => AddExpensePage(expense: ex)),
                  );
                  if (result == true) fetchExpenses();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit), title: Text('Editar'))),
                const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete, color: Colors.red), title: Text('Eliminar', style: TextStyle(color: Colors.red)))),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gastos de la Finca', style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.purple.shade700,
          foregroundColor: Colors.white,
          bottom: TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(text: 'GANADERÍA', icon: FaIcon(FontAwesomeIcons.cow, size: 26, color: Colors.white)),
              Tab(text: 'AGRICULTURA', icon: FaIcon(FontAwesomeIcons.seedling, size: 26, color: Colors.white)),
            ],
            labelStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        body: isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildExpenseList('Ganadería'),
                  _buildExpenseList('Agricultura'),
                ],
              ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            final result = await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AddExpensePage()),
            );
            if (result == true) fetchExpenses();
          },
          label: const Text('REGISTRAR GASTO', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
          icon: const FaIcon(FontAwesomeIcons.circlePlus, size: 26, color: Colors.white),
          backgroundColor: Colors.purple.shade800,
        ),
      ),
    );
  }
}

class AddExpensePage extends StatefulWidget {
  final Map<String, dynamic>? expense;
  const AddExpensePage({super.key, this.expense});

  @override
  State<AddExpensePage> createState() => _AddExpensePageState();
}

class _AddExpensePageState extends State<AddExpensePage> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descController = TextEditingController();
  String? _selectedCategory;
  String _selectedSector = 'Ganadería';
  DateTime _selectedDate = DateTime.now();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.expense != null) {
      _amountController.text = widget.expense!['amount'].toString();
      _descController.text = widget.expense!['description'] ?? '';
      _selectedCategory = widget.expense!['category'];
      _selectedSector = widget.expense!['sector'];
      _selectedDate = DateTime.parse(widget.expense!['date']);
    }
  }

  final List<String> _categories = [
    'ALIMENTO (Concentrado/Silo)',
    'MEDICINAS / VETERINARIO',
    'JORNALES / CUIDADORES',
    'TRANSPORTE',
    'MANTENIMIENTO / EQUIPOS',
    'OTROS GASTOS',
  ];

  Future<void> _saveExpense() async {
    if (!_formKey.currentState!.validate() || _selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor elija una categoría y monto')),
      );
      return;
    }
    setState(() => _isSaving = true);

    try {
      final url = widget.expense == null 
        ? '$apiBaseUrl/expenses/' 
        : '$apiBaseUrl/expenses/${widget.expense!['id']}';
      
      final method = widget.expense == null ? http.post : http.patch;

      final response = await method(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'date': _selectedDate.toIso8601String().split('T')[0],
          'category': _selectedCategory,
          'amount': double.parse(_amountController.text),
          'description': _descController.text,
          'sector': _selectedSector,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(widget.expense == null ? '¡Gasto registrado!' : '¡Gasto actualizado!')),
          );
          Navigator.pop(context, true);
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error de conexión')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.expense == null ? 'Nuevo Gasto' : 'Editar Gasto'),
        backgroundColor: Colors.purple.shade700,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.purple.shade700, borderRadius: BorderRadius.circular(8)),
                child: const Text('SECTOR', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                value: _selectedSector,
                isExpanded: true,
                items: ['Ganadería', 'Agricultura'].map((s) {
                  return DropdownMenuItem<String>(
                    value: s,
                    child: Text(s, style: const TextStyle(fontSize: 22), overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _selectedSector = v!),
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
              const SizedBox(height: 30),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.purple.shade700, borderRadius: BorderRadius.circular(8)),
                child: const Text('CATEGORÍA', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                hint: const Text('Elija una categoría', style: TextStyle(fontSize: 22)),
                value: _selectedCategory,
                isExpanded: true,
                items: _categories.map((c) {
                  return DropdownMenuItem<String>(
                    value: c,
                    child: Text(c, style: const TextStyle(fontSize: 20), overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _selectedCategory = v),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.all(20),
                ),
              ),
              const SizedBox(height: 30),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.purple.shade700, borderRadius: BorderRadius.circular(8)),
                child: const Text('VALOR', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 15),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  prefixText: r'$ ',
                  hintText: '0',
                ),
                validator: (v) => v!.isEmpty ? 'Ingrese el valor' : null,
              ),
              const SizedBox(height: 30),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: Colors.purple.shade700, borderRadius: BorderRadius.circular(8)),
                  child: const Text('FECHA', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                ),
                subtitle: Text(
                  DateFormat("EEEE, d 'de' MMMM 'de' y", 'es_ES').format(_selectedDate).toUpperCase(),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.purple),
                ),
                trailing: const Icon(Icons.calendar_month, size: 60, color: Colors.purple),
                onTap: () async {
                  final p = await showDatePicker(
                    context: context,
                    locale: const Locale('es', 'ES'),
                    initialDate: _selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                    helpText: 'DÍA DEL GASTO',
                  );
                  if (p != null) setState(() => _selectedDate = p);
                },
              ),
              const SizedBox(height: 30),
              const Text('Nota adicional (Opcional):', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              TextFormField(
                controller: _descController,
                style: const TextStyle(fontSize: 22),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'Ej: Factura #123, Pago a ramiro, etc.',
                ),
              ),
              const SizedBox(height: 50),
              SizedBox(
                width: double.infinity,
                height: 80,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purple.shade800,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: _isSaving ? null : _saveExpense,
                  child: _isSaving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(widget.expense == null ? 'REGISTRAR GASTO' : 'GUARDAR CAMBIOS', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  Map<String, dynamic> summary = {};
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchSummary();
  }

  Future<void> fetchSummary() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/reports/summary'));
      if (response.statusCode == 200) {
        setState(() {
          summary = json.decode(response.body);
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Resumen Financiero'),
        backgroundColor: Colors.teal.shade700,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: Colors.blueGrey.shade800, borderRadius: BorderRadius.circular(8)),
                    child: const Text('RESUMEN GENERAL', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                  const SizedBox(height: 20),
                  _buildSectorSummary("TOTAL DE LA FINCA", summary['total'], Colors.blueGrey),
                  
                  const Divider(height: 50, thickness: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: Colors.teal.shade800, borderRadius: BorderRadius.circular(8)),
                    child: const Text('DETALLE POR SECTOR', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                  const SizedBox(height: 20),
                  _buildSectorSummary("🐄 GANADERÍA", summary['livestock'], Colors.green.shade800),
                  const SizedBox(height: 20),
                  _buildSectorSummary("🌱 AGRICULTURA", summary['agriculture'], Colors.teal.shade800),
                  
                  const Divider(height: 60, thickness: 2),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.blueGrey.shade50,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.blueGrey.shade200),
                    ),
                    child: Column(
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.description, color: Colors.blueGrey),
                            SizedBox(width: 10),
                            Expanded(child: Text('REPORTE PARA CONTABILIDAD', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey))),
                          ],
                        ),
                        const SizedBox(height: 15),
                        const Text('Genera un archivo CSV compatible con Excel con todos los movimientos de ingresos y gastos de la finca.', style: TextStyle(color: Colors.blueGrey)),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 60,
                          child: ElevatedButton.icon(
                            onPressed: _downloadTaxReport,
                            icon: const Icon(Icons.download, color: Colors.white, size: 28),
                            label: const Text('DESCARGAR REPORTE TRIBUTARIO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.indigo.shade800, 
                              elevation: 4,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }

  Future<void> _downloadTaxReport() async {
    try {
      final url = '$apiBaseUrl/reports/tax-report';
      final anchor = html.AnchorElement(href: url)
        ..setAttribute("download", "reporte_impuestos_agrosoft.xlsx")
        ..click();
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Descargando reporte Excel...'), backgroundColor: Colors.green),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al descargar: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Widget _buildSectorSummary(String title, Map<String, dynamic>? data, Color themeColor) {
    if (data == null) return const SizedBox();
    final double bal = (data['balance'] ?? 0.0).toDouble();
    
    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: themeColor.withOpacity(0.3), width: 2),
        ),
        child: Column(
          children: [
            Text(title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: themeColor)),
            const Divider(height: 30),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.arrow_upward, color: Colors.green.shade700, size: 20),
                    const SizedBox(width: 8),
                    const Text("Ingresos:", style: TextStyle(fontSize: 18, color: Colors.black54)),
                  ],
                ),
                Text("\$ ${(data['total_sales'] ?? 0).toStringAsFixed(0)}", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green.shade800)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.arrow_downward, color: Colors.red.shade700, size: 20),
                    const SizedBox(width: 8),
                    const Text("Gastos:", style: TextStyle(fontSize: 18, color: Colors.black54)),
                  ],
                ),
                Text("\$ ${(data['total_expenses'] ?? 0).toStringAsFixed(0)}", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.red.shade800)),
              ],
            ),
            const Divider(height: 40),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("BALANCE:", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: (bal >= 0 ? Colors.green.shade50 : Colors.red.shade50),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    "\$ ${bal.toStringAsFixed(0)}",
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: bal >= 0 ? Colors.green.shade900 : Colors.red.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final String title;
  final double amount;
  final Color color;
  final IconData icon;

  const _ReportCard({required this.title, required this.amount, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        leading: CircleAvatar(
          backgroundColor: color,
          radius: 30,
          child: Icon(icon, color: Colors.white, size: 35),
        ),
        title: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        trailing: Text(
          "\$ ${amount.toStringAsFixed(0)}",
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: color),
        ),
      ),
    );
  }
}

class InseminationPage extends StatefulWidget {
  const InseminationPage({super.key});

  @override
  State<InseminationPage> createState() => _InseminationPageState();
}

class _InseminationPageState extends State<InseminationPage> {
  List<dynamic> inseminations = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchInseminations();
  }

  Future<void> fetchInseminations() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/inseminations/'));
      if (response.statusCode == 200) {
        setState(() {
          inseminations = json.decode(response.body);
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _deleteInsemination(int id) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Eliminación'),
        content: const Text('¿Está seguro de que desea eliminar este registro de inseminación?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCELAR')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ELIMINAR', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      try {
        final response = await http.delete(Uri.parse('$apiBaseUrl/inseminations/$id'));
        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registro eliminado')));
          fetchInseminations();
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al eliminar')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inseminación y Partos'),
        backgroundColor: Colors.pink.shade600,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(15),
              itemCount: inseminations.length,
              itemBuilder: (context, index) {
                final ins = inseminations[index];
                final bool isUrgent = ins['estimated_birth_date'] != null &&
                    DateTime.parse(ins['estimated_birth_date']).difference(DateTime.now()).inDays < 7;

                return Card(
                  elevation: 5,
                  margin: const EdgeInsets.only(bottom: 15),
                  color: isUrgent ? Colors.red.shade50 : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                    side: isUrgent ? BorderSide(color: Colors.red.shade800, width: 2) : BorderSide.none,
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(15),
                    leading: CircleAvatar(
                      backgroundColor: Colors.pink.shade100,
                      radius: 35,
                      child: FaIcon(FontAwesomeIcons.venusMars, color: Colors.pink.shade800, size: 40),
                    ),
                    title: Text(
                      "Estado: ${ins['status'].toUpperCase()}",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: ins['status'] == 'Confirmada (Cargada)' ? Colors.green.shade800 : Colors.black,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Vaca: ${ins['animal_name']} (${ins['animal_breed']})", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF1E5648))),
                        Text("Toro: ${ins['bull_breed']}", style: const TextStyle(fontSize: 20)),
                        const SizedBox(height: 5),
                        Text(
                          "Parto Estimado: ${ins['estimated_birth_date']}",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: isUrgent ? FontWeight.bold : FontWeight.normal,
                            color: isUrgent ? Colors.red.shade800 : Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                    trailing: PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, size: 30),
                      onSelected: (val) async {
                        if (val == 'delete') {
                          _deleteInsemination(ins['id']);
                        } else if (val == 'edit') {
                          final res = await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => AddInseminationPage(insemination: ins)),
                          );
                          if (res == true) fetchInseminations();
                        } else if (val == 'Parto Exitoso') {
                          final res = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => RegisterBirthPage(
                                inseminationId: ins['id'],
                                motherId: ins['animal_id'],
                                motherBreed: ins['animal_breed'] ?? 'N/A',
                                fatherBreed: ins['bull_breed'] ?? 'N/A',
                              ),
                            ),
                          );
                          if (res == true) fetchInseminations();
                        } else {
                          await http.patch(
                            Uri.parse('$apiBaseUrl/inseminations/${ins['id']}'),
                            headers: {'Content-Type': 'application/json'},
                            body: json.encode({'status': val}),
                          );
                          fetchInseminations();
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit), title: Text('Editar'))),
                        const PopupMenuItem(value: 'Confirmada (Cargada)', child: Text('Confirmar Preñez')),
                        const PopupMenuItem(value: 'Fallida', child: Text('Marcar como Fallida')),
                        const PopupMenuItem(value: 'Parto Exitoso', child: Text('Inscribir Nacimiento 🐣')),
                        const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete, color: Colors.red), title: Text('Eliminar', style: TextStyle(color: Colors.red)))),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final res = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddInseminationPage()),
          );
          if (res == true) fetchInseminations();
        },
        label: const Text('NUEVA INSEMINACIÓN', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
        icon: const Icon(Icons.add, size: 30, color: Colors.white),
        backgroundColor: Colors.pink.shade700,
      ),
    );
  }
}

class AddInseminationPage extends StatefulWidget {
  final Map<String, dynamic>? insemination;
  const AddInseminationPage({super.key, this.insemination});

  @override
  State<AddInseminationPage> createState() => _AddInseminationPageState();
}

class _AddInseminationPageState extends State<AddInseminationPage> {
  int? _selectedCowId;
  String? _bullBreed;
  DateTime _insDate = DateTime.now();
  List<dynamic> _animals = [];
  bool _isSaving = false;

  final List<String> _breeds = ['Gyr', 'Holstein', 'Jersey', 'Brahman', 'Brown Swiss', 'Pardo Suizo', 'F1 (Cruce)'];

  @override
  void initState() {
    super.initState();
    if (widget.insemination != null) {
      _selectedCowId = widget.insemination!['animal_id'];
      _bullBreed = widget.insemination!['bull_breed'];
      _insDate = DateTime.parse(widget.insemination!['date']);
    }
    _fetchCows();
  }

  Future<void> _fetchCows() async {
    final response = await http.get(Uri.parse('$apiBaseUrl/animals/'));
    if (response.statusCode == 200) {
      setState(() => _animals = json.decode(response.body));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Registrar Inseminación'), backgroundColor: Colors.pink.shade600),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('¿Qué vaca se inseminó?', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            DropdownButtonFormField<int>(
              items: _animals.map((a) => DropdownMenuItem(value: (a['id'] as int), child: Text(a['name'] + " - " + a['tag_id']))).toList(),
              onChanged: (v) => _selectedCowId = v,
              decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.all(20)),
            ),
            const SizedBox(height: 30),
            const Text('Raza del Toro:', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            DropdownButtonFormField<String>(
              items: _breeds.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
              onChanged: (v) => _bullBreed = v,
              decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.all(20)),
            ),
            const SizedBox(height: 30),
            ListTile(
              title: const Text('Fecha Inseminación:', style: TextStyle(fontSize: 22)),
              subtitle: Text(DateFormat("d 'de' MMMM 'de' y", 'es_ES').format(_insDate), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              trailing: const Icon(Icons.calendar_today, size: 40, color: Colors.pink),
              onTap: () async {
                final d = await showDatePicker(context: context, initialDate: _insDate, firstDate: DateTime(2020), lastDate: DateTime.now());
                if (d != null) setState(() => _insDate = d);
              },
            ),
            const SizedBox(height: 40),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(15)),
              child: Column(
                children: [
                  const Text('PROBABILIDAD GENÉTICA (CRÍA):', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Text('50% ${_bullBreed ?? "???"} / 50% de la Madre', style: const TextStyle(fontSize: 20)),
                  const SizedBox(height: 10),
                  Text('PARTO ESTIMADO PARA EL:', style: TextStyle(color: Colors.blue.shade900)),
                  Text(DateFormat("d 'de' MMMM 'de' y", 'es_ES').format(_insDate.add(const Duration(days: 283))),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            const SizedBox(height: 50),
            SizedBox(
              width: double.infinity,
              height: 80,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.pink.shade700, foregroundColor: Colors.white),
                onPressed: _isSaving ? null : () async {
                  setState(() => _isSaving = true);
                  final url = widget.insemination == null
                      ? '$apiBaseUrl/inseminations/'
                      : '$apiBaseUrl/inseminations/${widget.insemination!['id']}';
                  final method = widget.insemination == null ? http.post : http.patch;
                  
                  await method(
                    Uri.parse(url),
                    headers: {'Content-Type': 'application/json'},
                    body: json.encode({
                      'animal_id': _selectedCowId,
                      'date': _insDate.toIso8601String().split('T')[0],
                      'bull_breed': _bullBreed,
                      'observation': 'Registro manual',
                    }),
                  );
                  Navigator.pop(context, true);
                },
                child: const Text('GUARDAR INSEMINACIÓN', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RegisterBirthPage extends StatefulWidget {
  final int inseminationId;
  final int motherId;
  final String motherBreed;
  final String fatherBreed;
  const RegisterBirthPage({super.key, required this.inseminationId, required this.motherId, required this.motherBreed, required this.fatherBreed});

  @override
  State<RegisterBirthPage> createState() => _RegisterBirthPageState();
}

class _RegisterBirthPageState extends State<RegisterBirthPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _tagController = TextEditingController();
  DateTime _birthDate = DateTime.now();
  String _gender = 'Hembra';
  bool _isSaving = false;

  Future<void> _registerBirth() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final dateStr = _birthDate.toIso8601String().split('T')[0];
      // 1. Crear el nuevo animal (cría)
      final animalRes = await http.post(
        Uri.parse('$apiBaseUrl/animals/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'tag_id': _tagController.text,
          'name': _nameController.text,
          'gender': _gender,
          'mother_id': widget.motherId,
          'father_breed': widget.fatherBreed,
          'birth_date': dateStr,
          'breed': 'Cruce (${widget.fatherBreed})', // Raza sugerida
        }),
      );

      if (animalRes.statusCode == 200) {
        // 2. Cerrar la inseminación
        await http.patch(
          Uri.parse('$apiBaseUrl/inseminations/${widget.inseminationId}'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'status': 'Parto Exitoso',
            'actual_birth_date': dateStr,
          }),
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('¡Cría registrada y añadida a la lista! 🐄✨')));
          Navigator.pop(context, true);
        }
      } else {
        final error = json.decode(animalRes.body)['detail'];
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $error')));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error de conexión')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Inscribir Nacimiento'), backgroundColor: Colors.orange.shade700),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('¡Felicidades por la nueva cría!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.orange)),
              const SizedBox(height: 20),
              const Text('Número de Chapeta (Tag):', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              TextFormField(
                controller: _tagController,
                style: const TextStyle(fontSize: 24),
                decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Ej: CRIA-001'),
                validator: (v) => v!.isEmpty ? 'Póngale un número' : null,
              ),
              const SizedBox(height: 30),
              const Text('Nombre de la cría:', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              TextFormField(
                controller: _nameController,
                style: const TextStyle(fontSize: 24),
                decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Ej: Lucerito'),
                validator: (v) => v!.isEmpty ? 'Póngale un nombre' : null,
              ),
              const SizedBox(height: 30),
              const Text('Sexo:', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              Row(
                children: [
                  Expanded(
                    child: RadioListTile<String>(
                      title: const Text('Hembra', style: TextStyle(fontSize: 20)),
                      value: 'Hembra',
                      groupValue: _gender,
                      onChanged: (v) => setState(() => _gender = v!),
                    ),
                  ),
                  Expanded(
                    child: RadioListTile<String>(
                      title: const Text('Macho', style: TextStyle(fontSize: 20)),
                      value: 'Macho',
                      groupValue: _gender,
                      onChanged: (v) => setState(() => _gender = v!),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              ListTile(
                title: const Text('Fecha de Nacimiento:', style: TextStyle(fontSize: 22)),
                subtitle: Text(
                  DateFormat("EEEE, d 'de' MMMM 'de' y", 'es_ES').format(_birthDate).toUpperCase(),
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.orange),
                ),
                trailing: const Icon(Icons.calendar_today, size: 45, color: Colors.orange),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    locale: const Locale('es', 'ES'),
                    initialDate: _birthDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) setState(() => _birthDate = picked);
                },
              ),
              const SizedBox(height: 40),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)),
                child: Text(
                  "Genealogía: Hija de Madre #${widget.motherId} (${widget.motherBreed}) y Padre ${widget.fatherBreed}",
                  style: const TextStyle(fontSize: 18, fontStyle: FontStyle.italic),
                ),
              ),
              const SizedBox(height: 50),
              SizedBox(
                width: double.infinity,
                height: 80,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.orange.shade800, foregroundColor: Colors.white),
                  onPressed: _isSaving ? null : _registerBirth,
                  child: const Text('REGISTRAR Y AÑADIR A LA LISTA', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- PANTALLAS DE AGRICULTURA ---

class CropsPage extends StatefulWidget {
  const CropsPage({super.key});

  @override
  State<CropsPage> createState() => _CropsPageState();
}

class _CropsPageState extends State<CropsPage> {
  List<dynamic> crops = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchCrops();
  }

  Future<void> fetchCrops() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/crops/'));
      if (response.statusCode == 200) {
        setState(() {
          crops = json.decode(response.body);
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _deleteCrop(int id) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Eliminación'),
        content: const Text('¿Eliminar este cultivo? Se perderán todos los registros asociados.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCELAR')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('ELIMINAR', style: TextStyle(color: Colors.red))),
        ],
      ),
    ) ?? false;

    if (confirm) {
      try {
        final res = await http.delete(Uri.parse('$apiBaseUrl/crops/$id'));
        if (res.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cultivo eliminado')));
          fetchCrops();
        }
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestión de Cultivos'),
        backgroundColor: Colors.green.shade800,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(15),
              itemCount: crops.length,
              itemBuilder: (context, index) {
                final c = crops[index];
                return Card(
                  elevation: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(15),
                    leading: CircleAvatar(
                      backgroundColor: Colors.green.shade100,
                      radius: 30,
                      child: const Icon(Icons.grass, color: Colors.green, size: 30),
                    ),
                    title: Text(
                      c['crop_name'],
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      "Campo: ${c['field_or_lot']}\nEstado: ${c['status']}",
                      style: const TextStyle(fontSize: 18),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (val) async {
                        if (val == 'delete') {
                          _deleteCrop(c['id']);
                        } else if (val == 'edit') {
                          final res = await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => AddCropPage(crop: c)),
                          );
                          if (res == true) fetchCrops();
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit), title: Text('Editar'))),
                        const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete, color: Colors.red), title: Text('Eliminar', style: TextStyle(color: Colors.red)))),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final res = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddCropPage()),
          );
          if (res == true) fetchCrops();
        },
        label: const Text('NUEVO CULTIVO', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        icon: const Icon(Icons.add, color: Colors.white),
        backgroundColor: Colors.green.shade800,
      ),
    );
  }
}

class AddCropPage extends StatefulWidget {
  final Map<String, dynamic>? crop;
  const AddCropPage({super.key, this.crop});

  @override
  State<AddCropPage> createState() => _AddCropPageState();
}

class _AddCropPageState extends State<AddCropPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _varietyController = TextEditingController();
  final _lotController = TextEditingController();
  DateTime _plantingDate = DateTime.now();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.crop != null) {
      _nameController.text = widget.crop!['crop_name'];
      _varietyController.text = widget.crop!['variety'] ?? '';
      _lotController.text = widget.crop!['field_or_lot'];
      _plantingDate = DateTime.parse(widget.crop!['planting_date']);
    }
  }

  Future<void> _saveCrop() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final url = widget.crop == null 
        ? '$apiBaseUrl/crops/' 
        : '$apiBaseUrl/crops/${widget.crop!['id']}';
      
      final method = widget.crop == null ? http.post : http.patch;

      final response = await method(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'crop_name': _nameController.text,
          'variety': _varietyController.text,
          'planting_date': _plantingDate.toIso8601String().split('T')[0],
          'field_or_lot': _lotController.text,
          'status': widget.crop == null ? 'Creciendo' : widget.crop!['status'],
        }),
      );

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(widget.crop == null ? '¡Cultivo registrado!' : '¡Cultivo actualizado!')),
          );
          Navigator.pop(context, true);
        }
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error de conexión')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Registrar Cultivo'), backgroundColor: Colors.green.shade800, foregroundColor: Colors.white),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('¿Qué vas a sembrar?', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Ej: Tomate, Lechuga'),
                validator: (v) => v!.isEmpty ? 'Ingrese el nombre' : null,
              ),
              const SizedBox(height: 25),
              const Text('Variedad (Opcional):', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              TextFormField(
                controller: _varietyController,
                decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Ej: Cherry, Batavia'),
              ),
              const SizedBox(height: 25),
              const Text('Lote o Campo:', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              TextFormField(
                controller: _lotController,
                decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Ej: Lote Norte, Sector 1'),
                validator: (v) => v!.isEmpty ? 'Ingrese el lote' : null,
              ),
              const SizedBox(height: 30),
              ListTile(
                title: const Text('Fecha de Siembra:', style: TextStyle(fontSize: 22)),
                subtitle: Text(DateFormat("d 'de' MMMM 'de' y", 'es_ES').format(_plantingDate), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                trailing: const Icon(Icons.calendar_today, size: 40, color: Colors.green),
                onTap: () async {
                  final d = await showDatePicker(context: context, initialDate: _plantingDate, firstDate: DateTime(2020), lastDate: DateTime.now());
                  if (d != null) setState(() => _plantingDate = d);
                },
              ),
              const SizedBox(height: 50),
              SizedBox(
                width: double.infinity,
                height: 70,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade800, foregroundColor: Colors.white),
                  onPressed: _isSaving ? null : _saveCrop,
                  child: const Text('GUARDAR CULTIVO', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class IrrigationsPage extends StatefulWidget {
  const IrrigationsPage({super.key});

  @override
  State<IrrigationsPage> createState() => _IrrigationsPageState();
}

class _IrrigationsPageState extends State<IrrigationsPage> {
  List<dynamic> irrigations = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchIrrigations();
  }

  Future<void> fetchIrrigations() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/irrigations/'));
      if (response.statusCode == 200) {
        setState(() {
          irrigations = json.decode(response.body);
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _deleteIrrigation(int id) async {
    bool confirm = await showDialog(
      context: context, builder: (ctx) => AlertDialog(
        title: const Text('Confirmar Eliminación'),
        content: const Text('¿Eliminar este registro de riego?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCELAR')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ELIMINAR', style: TextStyle(color: Colors.red))),
        ],
      )
    ) ?? false;
    if (confirm) {
      final response = await http.delete(Uri.parse('$apiBaseUrl/irrigations/$id'));
      if (response.statusCode == 200) { fetchIrrigations(); }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Control de Riego'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(15),
              itemCount: irrigations.length,
              itemBuilder: (context, index) {
                final r = irrigations[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: const Icon(Icons.water_drop, color: Colors.blue, size: 40),
                    title: Text("Riego del ${r['irrigation_date']}", style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text("Método: ${r['irrigation_method']}\nCantidad: ${r['water_amount']} m3"),
                    trailing: PopupMenuButton<String>(
                      onSelected: (val) async {
                        if (val == 'edit') {
                          final res = await Navigator.push(context, MaterialPageRoute(builder: (context) => AddIrrigationPage(irrigation: r)));
                          if (res == true) fetchIrrigations();
                        } else if (val == 'delete') {
                          _deleteIrrigation(r['id']);
                        }
                      },
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit), title: Text('Editar'))),
                        const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete, color: Colors.red), title: Text('Eliminar', style: TextStyle(color: Colors.red)))),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final res = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddIrrigationPage()),
          );
          if (res == true) fetchIrrigations();
        },
        label: const Text('REGISTRAR RIEGO', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        icon: const Icon(Icons.add, color: Colors.white),
        backgroundColor: Colors.blue.shade800,
      ),
    );
  }
}

class AddIrrigationPage extends StatefulWidget {
  final Map<String, dynamic>? irrigation;
  const AddIrrigationPage({super.key, this.irrigation});

  @override
  State<AddIrrigationPage> createState() => _AddIrrigationPageState();
}

class _AddIrrigationPageState extends State<AddIrrigationPage> {
  final _formKey = GlobalKey<FormState>();
  int? _selectedCropId;
  List<dynamic> _crops = [];
  final _amountController = TextEditingController();
  String _method = 'Goteo';
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    if (widget.irrigation != null) {
      _selectedCropId = widget.irrigation!['crop_id'];
      _amountController.text = widget.irrigation!['water_amount'].toString();
      _method = widget.irrigation!['irrigation_method'];
      _date = DateTime.parse(widget.irrigation!['irrigation_date']);
    }
    _fetchCrops();
  }

  Future<void> _fetchCrops() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/crops/'));
      if (response.statusCode == 200) {
        setState(() => _crops = json.decode(response.body));
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.irrigation == null ? 'Nuevo Riego' : 'Editar Riego'), backgroundColor: Colors.blue.shade700, foregroundColor: Colors.white),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Seleccionar Cultivo:', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              DropdownButtonFormField<int>(
                items: _crops.map((c) => DropdownMenuItem(value: c['id'] as int, child: Text(c['crop_name']))).toList(),
                onChanged: (v) => _selectedCropId = v,
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
              const SizedBox(height: 25),
              const Text('Cantidad de Agua (m3):', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
              const SizedBox(height: 25),
              const Text('Método:', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              DropdownButtonFormField<String>(
                value: _method,
                items: ['Goteo', 'Aspersión', 'Manual'].map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                onChanged: (v) => setState(() => _method = v!),
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 70,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade800, foregroundColor: Colors.white),
                  onPressed: () async {
                    if (_selectedCropId == null) return;
                    final url = widget.irrigation == null
                        ? '$apiBaseUrl/irrigations/'
                        : '$apiBaseUrl/irrigations/${widget.irrigation!['id']}';
                    final method = widget.irrigation == null ? http.post : http.patch;
                    
                    await method(
                      Uri.parse(url),
                      headers: {'Content-Type': 'application/json'},
                      body: json.encode({
                        'crop_id': _selectedCropId,
                        'irrigation_date': _date.toIso8601String().split('T')[0],
                        'water_amount': double.parse(_amountController.text),
                        'irrigation_method': _method,
                      }),
                    );
                    if (mounted) Navigator.pop(context, true);
                  },
                  child: const Text('GUARDAR RIEGO', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FertilizationsPage extends StatefulWidget {
  const FertilizationsPage({super.key});

  @override
  State<FertilizationsPage> createState() => _FertilizationsPageState();
}

class _FertilizationsPageState extends State<FertilizationsPage> {
  List<dynamic> data = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchData();
  }

  Future<void> fetchData() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/fertilizations/'));
      if (response.statusCode == 200) {
        setState(() {
          data = json.decode(response.body) ?? [];
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _deleteFertilization(int id) async {
    bool confirm = await showDialog(
      context: context, builder: (ctx) => AlertDialog(
        title: const Text('Confirmar Eliminación'),
        content: const Text('¿Eliminar esta fertilización?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCELAR')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ELIMINAR', style: TextStyle(color: Colors.red))),
        ],
      )
    ) ?? false;
    if (confirm) {
      final response = await http.delete(Uri.parse('$apiBaseUrl/fertilizations/$id'));
      if (response.statusCode == 200) { fetchData(); }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fertilización'), backgroundColor: Colors.teal, foregroundColor: Colors.white),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(15),
              itemCount: data.length,
              itemBuilder: (context, index) {
                final item = data[index];
                final productsJson = item['products_json'];
                final nextDueDate = item['next_due_date'];
                final isUpcoming = nextDueDate != null && DateTime.parse(nextDueDate).isBefore(DateTime.now().add(const Duration(days: 3)));

                return Card(
                  margin: const EdgeInsets.only(bottom: 15),
                  elevation: 4,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    leading: CircleAvatar(
                      backgroundColor: Colors.teal.shade100,
                      child: const Icon(Icons.science, color: Colors.teal),
                    ),
                    title: Text(item['fertilizer_name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 5),
                        Text("Fecha: ${item['application_date']}  •  Total: ${item['quantity']} kg"),
                        if (productsJson != null) ...[
                          const SizedBox(height: 5),
                          const Text("Composición:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ...List<dynamic>.from(json.decode(productsJson)).map((p) => 
                            Text("• ${p['name']}: ${p['qty']} kg", style: const TextStyle(fontSize: 12))
                          ),
                        ],
                        if (nextDueDate != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isUpcoming ? Colors.orange.shade100 : Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.notifications_active, size: 14, color: isUpcoming ? Colors.orange.shade900 : Colors.blue.shade900),
                                const SizedBox(width: 5),
                                Text(
                                  "Próxima fumigación: ${DateFormat('dd/MM/yyyy').format(DateTime.parse(nextDueDate))}",
                                  style: TextStyle(
                                    fontSize: 12, 
                                    fontWeight: FontWeight.bold,
                                    color: isUpcoming ? Colors.orange.shade900 : Colors.blue.shade900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (val) async {
                        if (val == 'edit') {
                          final res = await Navigator.push(context, MaterialPageRoute(builder: (context) => AddFertilizationPage(fertilization: item)));
                          if (res == true) fetchData();
                        } else if (val == 'delete') {
                          _deleteFertilization(item['id']);
                        }
                      },
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit), title: Text('Editar'))),
                        const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete, color: Colors.red), title: Text('Eliminar', style: TextStyle(color: Colors.red)))),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final res = await Navigator.push(context, MaterialPageRoute(builder: (context) => const AddFertilizationPage()));
          if (res == true) fetchData();
        },
        label: const Text('NUEVA FERTILIZACIÓN', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        icon: const Icon(Icons.add, color: Colors.white),
        backgroundColor: Colors.teal.shade700,
      ),
    );
  }
}

class AddFertilizationPage extends StatefulWidget {
  final Map<String, dynamic>? fertilization;
  const AddFertilizationPage({super.key, this.fertilization});

  @override
  State<AddFertilizationPage> createState() => _AddFertilizationPageState();
}

class _AddFertilizationPageState extends State<AddFertilizationPage> {
  final _formKey = GlobalKey<FormState>();
  List<int> _selectedCropIds = [];
  List<dynamic> _crops = [];
  final _nameController = TextEditingController();
  final _qtyController = TextEditingController();
  List<Map<String, dynamic>> _addedProducts = [];
  DateTime _date = DateTime.now();
  DateTime? _nextDueDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.fertilization != null) {
      _selectedCropIds = [widget.fertilization!['crop_id']];
      _nameController.text = widget.fertilization!['fertilizer_name'] ?? '';
      _qtyController.text = widget.fertilization!['quantity'].toString();
      _date = DateTime.parse(widget.fertilization!['application_date']);
      if (widget.fertilization!['next_due_date'] != null) {
        _nextDueDate = DateTime.parse(widget.fertilization!['next_due_date']);
      }
      if (widget.fertilization!['products_json'] != null) {
        try {
          _addedProducts = List<Map<String, dynamic>>.from(json.decode(widget.fertilization!['products_json']));
        } catch (_) {}
      }
    }
    _fetchCrops();
  }

  Future<void> _fetchCrops() async {
    final response = await http.get(Uri.parse('$apiBaseUrl/crops/'));
    if (response.statusCode == 200) setState(() => _crops = json.decode(response.body) ?? []);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.fertilization == null ? 'Registrar Fertilizante' : 'Editar Fertilización'), backgroundColor: Colors.teal, foregroundColor: Colors.white),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              const Text('CULTIVOS A FERTILIZAR', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
              const SizedBox(height: 10),
              InkWell(
                onTap: widget.fertilization == null ? () async {
                  final selected = await showDialog<List<int>>(
                    context: context,
                    builder: (ctx) => _MultiCropSelectorDialog(
                      allCrops: _crops,
                      initialSelected: _selectedCropIds,
                    ),
                  );
                  if (selected != null) setState(() => _selectedCropIds = selected);
                } : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
                  decoration: BoxDecoration(border: Border.all(color: Colors.grey), borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      Icon(Icons.agriculture, color: Colors.teal.shade700),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          (_selectedCropIds?.isEmpty ?? true)
                            ? 'Seleccionar Cultivos...' 
                            : _selectedCropIds!.length == (_crops?.length ?? 0) 
                              ? 'TODOS LOS CULTIVOS' 
                              : '${_selectedCropIds!.length} cultivo(s) seleccionado(s)',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      if (widget.fertilization == null) const Icon(Icons.arrow_drop_down),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Sección de Productos
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.grey.shade50,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('PRODUCTOS / MEZCLA', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _addedProducts.add({'name': '', 'qty': ''});
                            });
                          },
                          icon: const Icon(Icons.add_circle),
                          label: const Text('Añadir Producto'),
                        ),
                      ],
                    ),
                    if (_addedProducts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Text('Si usa varios productos, añadálos aquí. Si solo usa uno, puede usar los campos de abajo.', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                      ),
                    ..._addedProducts.asMap().entries.map((entry) {
                      int idx = entry.key;
                      Map<String, dynamic> product = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                initialValue: product['name'],
                                decoration: const InputDecoration(labelText: 'Producto', isDense: true),
                                onChanged: (v) => _addedProducts[idx]['name'] = v,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                initialValue: product['qty'],
                                decoration: const InputDecoration(labelText: 'Cant.', isDense: true),
                                keyboardType: TextInputType.number,
                                onChanged: (v) => _addedProducts[idx]['qty'] = v,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.remove_circle, color: Colors.red),
                              onPressed: () => setState(() => _addedProducts.removeAt(idx)),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (_addedProducts.isEmpty) ...[
                TextFormField(controller: _nameController, decoration: const InputDecoration(labelText: 'Nombre del Fertilizante (Solo uno)', border: OutlineInputBorder())),
                const SizedBox(height: 20),
                TextFormField(controller: _qtyController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cantidad (kg)', border: OutlineInputBorder())),
                const SizedBox(height: 20),
              ],
              // Próxima Fumigación
              ListTile(
                title: Text(_nextDueDate == null ? 'Programar Fumigación' : 'Programada: ${_nextDueDate.toString().split(" ")[0]}'),
                subtitle: const Text('Opcional. Se mostrará una alerta.'),
                leading: const Icon(Icons.notifications_active, color: Colors.orange),
                trailing: IconButton(
                  icon: const Icon(Icons.calendar_month),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _nextDueDate ?? DateTime.now().add(const Duration(days: 30)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setState(() => _nextDueDate = picked);
                  },
                ),
              ),
              if (_nextDueDate != null)
                TextButton(
                  onPressed: () => setState(() => _nextDueDate = null),
                  child: const Text('Limpiar recordatorio', style: TextStyle(color: Colors.red)),
                ),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                  onPressed: _isSaving ? null : () async {
                    if (_selectedCropIds?.isEmpty ?? true) {
                       if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Por favor seleccione al menos un cultivo')));
                       return;
                    }
                    
                    setState(() => _isSaving = true);
                    
                    try {
                      String legacyName = _nameController.text;
                      double legacyQty = double.tryParse(_qtyController.text) ?? 0.0;
                      
                      if (_addedProducts.isNotEmpty) {
                         legacyName = _addedProducts.map((p) => p['name']).join(", ");
                         legacyQty = _addedProducts.fold(0.0, (sum, p) => sum + (double.tryParse(p['qty']?.toString() ?? '0') ?? 0.0));
                      }

                      if (widget.fertilization != null) {
                        // Editing: Single update
                         await http.patch(
                          Uri.parse('$apiBaseUrl/fertilizations/${widget.fertilization!['id']}'),
                          headers: {'Content-Type': 'application/json'},
                          body: json.encode({
                            'crop_id': _selectedCropIds.first,
                            'application_date': _date.toIso8601String().split('T')[0],
                            'fertilizer_name': legacyName,
                            'quantity': legacyQty,
                            'next_due_date': _nextDueDate?.toIso8601String().split('T')[0],
                            'products_json': _addedProducts.isNotEmpty ? json.encode(_addedProducts) : null,
                          }),
                        );
                      } else {
                        // New: Multi-create
                        for (int cropId in _selectedCropIds) {
                          await http.post(
                            Uri.parse('$apiBaseUrl/fertilizations/'),
                            headers: {'Content-Type': 'application/json'},
                            body: json.encode({
                              'crop_id': cropId,
                              'application_date': _date.toIso8601String().split('T')[0],
                              'fertilizer_name': legacyName,
                              'quantity': legacyQty,
                              'next_due_date': _nextDueDate?.toIso8601String().split('T')[0],
                              'products_json': _addedProducts.isNotEmpty ? json.encode(_addedProducts) : null,
                            }),
                          );
                        }
                      }
                      if (mounted) Navigator.pop(context, true);
                    } catch (e) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al guardar datos')));
                    } finally {
                      if (mounted) setState(() => _isSaving = false);
                    }
                  },
                  child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text('GUARDAR FERTILIZACIÓN', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PestsPage extends StatefulWidget {
  const PestsPage({super.key});

  @override
  State<PestsPage> createState() => _PestsPageState();
}

class _PestsPageState extends State<PestsPage> {
  List<dynamic> data = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchData();
  }

  Future<void> fetchData() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/pests/'));
      if (response.statusCode == 200) {
        setState(() {
          data = json.decode(response.body) ?? [];
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _deletePest(int id) async {
    bool confirm = await showDialog(
      context: context, builder: (ctx) => AlertDialog(
        title: const Text('Confirmar Eliminación'),
        content: const Text('¿Eliminar este reporte de plaga?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCELAR')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ELIMINAR', style: TextStyle(color: Colors.red))),
        ],
      )
    ) ?? false;
    if (confirm) {
      final response = await http.delete(Uri.parse('$apiBaseUrl/pests/$id'));
      if (response.statusCode == 200) { fetchData(); }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Monitoreo de Plagas'), backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(15),
              itemCount: data.length,
              itemBuilder: (context, index) {
                final item = data[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: const Icon(Icons.bug_report, color: Colors.red, size: 40),
                    title: Text(item['pest_type'], style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text("Tratamiento: ${item['treatment']}\nReportado: ${item['report_date']}"),
                    trailing: PopupMenuButton<String>(
                      onSelected: (val) async {
                        if (val == 'edit') {
                          final res = await Navigator.push(context, MaterialPageRoute(builder: (context) => AddPestPage(pest: item)));
                          if (res == true) fetchData();
                        } else if (val == 'delete') {
                          _deletePest(item['id']);
                        }
                      },
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit), title: Text('Editar'))),
                        const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete, color: Colors.red), title: Text('Eliminar', style: TextStyle(color: Colors.red)))),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final res = await Navigator.push(context, MaterialPageRoute(builder: (context) => const AddPestPage()));
          if (res == true) fetchData();
        },
        label: const Text('REPORTAR PLAGA', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        icon: const Icon(Icons.warning_amber, color: Colors.white),
        backgroundColor: Colors.red.shade800,
      ),
    );
  }
}

class AddPestPage extends StatefulWidget {
  final Map<String, dynamic>? pest;
  const AddPestPage({super.key, this.pest});

  @override
  State<AddPestPage> createState() => _AddPestPageState();
}

class _AddPestPageState extends State<AddPestPage> {
  final _formKey = GlobalKey<FormState>();
  List<int> _selectedCropIds = [];
  List<dynamic> _crops = [];
  final _typeController = TextEditingController();
  final _treatmentController = TextEditingController();
  DateTime _date = DateTime.now();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.pest != null) {
      _selectedCropIds = [widget.pest!['crop_id']];
      _typeController.text = widget.pest!['pest_type'];
      _treatmentController.text = widget.pest!['treatment'] ?? '';
      _date = DateTime.parse(widget.pest!['report_date']);
    }
    _fetchCrops();
  }

  Future<void> _fetchCrops() async {
    final response = await http.get(Uri.parse('$apiBaseUrl/crops/'));
    if (response.statusCode == 200) setState(() => _crops = json.decode(response.body) ?? []);
  }

  void _showCropSelector() async {
    final selected = await showDialog<List<int>>(
      context: context,
      builder: (ctx) => _MultiCropSelectorDialog(
        allCrops: _crops,
        initialSelected: _selectedCropIds,
      ),
    );
    if (selected != null) setState(() => _selectedCropIds = selected);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.pest == null ? 'Nuevo Reporte de Plaga' : 'Editar Reporte de Plaga'), backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('CULTIVOS AFECTADOS', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
              const SizedBox(height: 10),
              InkWell(
                onTap: widget.pest == null ? _showCropSelector : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
                  decoration: BoxDecoration(border: Border.all(color: Colors.grey), borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      Icon(Icons.agriculture, color: Colors.green.shade700),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          (_selectedCropIds?.isEmpty ?? true)
                            ? 'Seleccionar Cultivos...' 
                            : _selectedCropIds!.length == (_crops?.length ?? 0) 
                              ? 'TODOS LOS CULTIVOS' 
                              : '${_selectedCropIds!.length} cultivo(s) seleccionado(s)',
                        ),
                      ),
                      if (widget.pest == null) const Icon(Icons.arrow_drop_down),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(controller: _typeController, decoration: const InputDecoration(labelText: 'Tipo de Plaga/Enfermedad', border: OutlineInputBorder())),
              const SizedBox(height: 20),
              TextFormField(controller: _treatmentController, decoration: const InputDecoration(labelText: 'Tratamiento Aplicado', border: OutlineInputBorder()), maxLines: 3),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade800, foregroundColor: Colors.white),
                  onPressed: _isSaving ? null : () async {
                    if (_selectedCropIds?.isEmpty ?? true) {
                       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Por favor seleccione al menos un cultivo')));
                       return;
                    }
                    
                    setState(() => _isSaving = true);
                    
                    try {
                      if (widget.pest != null) {
                        // Editing: Single update
                        await http.patch(
                          Uri.parse('$apiBaseUrl/pests/${widget.pest!['id']}'),
                          headers: {'Content-Type': 'application/json'},
                          body: json.encode({
                            'crop_id': _selectedCropIds.first,
                            'report_date': _date.toIso8601String().split('T')[0],
                            'pest_type': _typeController.text,
                            'treatment': _treatmentController.text,
                          }),
                        );
                      } else {
                        // New: Multi-create
                        for (int cropId in _selectedCropIds) {
                          await http.post(
                            Uri.parse('$apiBaseUrl/pests/'),
                            headers: {'Content-Type': 'application/json'},
                            body: json.encode({
                              'crop_id': cropId,
                              'report_date': _date.toIso8601String().split('T')[0],
                              'pest_type': _typeController.text,
                              'treatment': _treatmentController.text,
                            }),
                          );
                        }
                      }
                      if (mounted) Navigator.pop(context, true);
                    } catch (e) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al guardar')));
                    } finally {
                      if (mounted) setState(() => _isSaving = false);
                    }
                  },
                  child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text('REPORTAR AHORA'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HarvestsPage extends StatefulWidget {
  const HarvestsPage({super.key});

  @override
  State<HarvestsPage> createState() => _HarvestsPageState();
}

class _HarvestsPageState extends State<HarvestsPage> {
  List<dynamic> data = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchData();
  }

  Future<void> fetchData() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/harvests/'));
      if (response.statusCode == 200) {
        setState(() {
          data = json.decode(response.body) ?? [];
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> deleteHarvest(int id) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Eliminación'),
        content: const Text('¿Está seguro de que desea eliminar este registro de cosecha?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCELAR')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('ELIMINAR', style: TextStyle(color: Colors.red))),
        ],
      ),
    ) ?? false;

    if (confirm) {
      try {
        final response = await http.delete(Uri.parse('$apiBaseUrl/harvests/$id'));
        if (response.statusCode == 200) {
          fetchData();
        }
      } catch (e) {}
    }
  }

  void _showHarvestDetail(BuildContext context, Map<String, dynamic> item) {
    final double price = (item['unit_cost'] ?? 0.0).toDouble();
    final double total = (item['quantity'] * price).toDouble();
    final double paid = (item['paid_amount'] ?? total).toDouble();
    final double balance = total - paid;
    final bool isPending = balance > 0.1;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.info_outline, color: Colors.orange, size: 30),
            const SizedBox(width: 10),
            const Text('Detalle de Cosecha'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailRow("Cultivo", item['crop_name'] ?? "S/N"),
              _detailRow("Fecha", item['harvest_date']),
              _detailRow("Cantidad", "${item['quantity']} ${item['unit'] ?? 'uds'}"),
              _detailRow("Costo Unit.", "\$${price.toStringAsFixed(0)}"),
              _detailRow("Destino", item['destination'] ?? "S/N"),
              const Divider(height: 30),
              const Text("INFORMACIÓN DE PAGO", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange)),
              const SizedBox(height: 10),
              _detailRow("Comprador", item['buyer'] ?? "Consumidor Final"),
              _detailRow("Valor Total", "\$${total.toStringAsFixed(0)}", isBold: true),
              _detailRow("Monto Pagado", "\$${paid.toStringAsFixed(0)}"),
              _detailRow(
                "Estado", 
                isPending ? "PENDIENTE DE COBRO" : "TOTALMENTE PAGADO",
                color: isPending ? Colors.red : Colors.green,
                isBold: true,
              ),
              if (isPending) _detailRow("Saldo Pendiente", "\$${balance.toStringAsFixed(0)}", color: Colors.red, isBold: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CERRAR')),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _InvoiceUtility.generateAndPrintInvoice(item, item['crop_name'] ?? "Cosecha");
            },
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('VER FACTURA'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade700, foregroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text("$label:", style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
          Flexible(
            child: Text(
              value, 
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: color,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cosechas'), backgroundColor: Colors.orange.shade800, foregroundColor: Colors.white),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(15),
              itemCount: data.length,
              itemBuilder: (context, index) {
                final item = data[index];
                final double price = (item['unit_cost'] ?? 0.0).toDouble();
                final double total = (item['quantity'] * price).toDouble();
                final double paid = (item['paid_amount'] ?? total).toDouble();
                final bool isPending = (total - paid) > 0.1;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 4,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                    leading: CircleAvatar(
                      backgroundColor: Colors.orange.shade100,
                      radius: 25,
                      child: const Icon(Icons.inventory_2, color: Colors.orange, size: 30),
                    ),
                    title: Text(item['buyer'] ?? "CONSUMIDOR FINAL", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("${item['crop_name']?.toUpperCase() ?? 'COSECHA'} - Cant: ${item['quantity']} ${item['unit'] ?? 'uds'}", style: const TextStyle(fontSize: 14)),
                        Text("Fecha: ${item['harvest_date']}", style: const TextStyle(fontSize: 14)),
                        Row(
                          children: [
                            Text("Total: \$${total.toStringAsFixed(0)}", style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: isPending ? Colors.red.shade100 : Colors.green.shade100,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                isPending ? "PENDIENTE" : "PAGADO",
                                style: TextStyle(
                                  color: isPending ? Colors.red.shade900 : Colors.green.shade900,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    onTap: () => _showHarvestDetail(context, item),
                    trailing: PopupMenuButton<String>(
                      onSelected: (val) async {
                        if (val == 'edit') {
                          final res = await Navigator.push(context, MaterialPageRoute(builder: (context) => AddHarvestPage(harvest: item)));
                          if (res == true) fetchData();
                        } else if (val == 'delete') {
                          deleteHarvest(item['id']);
                        } else if (val == 'invoice') {
                          _InvoiceUtility.generateAndPrintInvoice(item, item['crop_name'] ?? "Cosecha");
                        } else if (val == 'whatsapp') {
                          _InvoiceUtility.shareViaWhatsApp(item, item['crop_name'] ?? "Cosecha");
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit), title: Text('Editar'))),
                        const PopupMenuItem(value: 'invoice', child: ListTile(leading: Icon(Icons.picture_as_pdf, color: Colors.blue), title: Text('Factura'))),
                        const PopupMenuItem(value: 'whatsapp', child: ListTile(leading: Icon(Icons.chat_bubble_outline, color: Colors.green), title: Text('WhatsApp'))),
                        const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete, color: Colors.red), title: Text('Eliminar', style: TextStyle(color: Colors.red)))),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final res = await Navigator.push(context, MaterialPageRoute(builder: (context) => const AddHarvestPage()));
          if (res == true) fetchData();
        },
        label: const Text('REGISTRAR COSECHA', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        icon: const Icon(Icons.add_shopping_cart, color: Colors.white),
        backgroundColor: Colors.orange.shade800,
      ),
    );
  }
}

class AddHarvestPage extends StatefulWidget {
  final Map<String, dynamic>? harvest;
  const AddHarvestPage({super.key, this.harvest});

  @override
  State<AddHarvestPage> createState() => _AddHarvestPageState();
}

class _AddHarvestPageState extends State<AddHarvestPage> {
  final _formKey = GlobalKey<FormState>();
  int? _selectedCropId;
  List<dynamic> _crops = [];
  final _qtyController = TextEditingController();
  final _destController = TextEditingController();
  final _costController = TextEditingController();
  String _selectedUnit = 'Unidad';
  DateTime _date = DateTime.now();
  double _total = 0.0;
  final _buyerController = TextEditingController();
  final _paidController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.harvest != null) {
      _selectedCropId = widget.harvest!['crop_id'];
      _qtyController.text = widget.harvest!['quantity'].toString();
      _destController.text = widget.harvest!['destination'] ?? '';
      _costController.text = widget.harvest!['unit_cost'].toString();
      _selectedUnit = widget.harvest!['unit'] ?? 'Unidad';
      _date = DateTime.parse(widget.harvest!['harvest_date']);
      _total = (widget.harvest!['quantity'] * widget.harvest!['unit_cost']).toDouble();
      _buyerController.text = widget.harvest!['buyer'] ?? '';
      _paidController.text = (widget.harvest!['paid_amount'] ?? _total).toString();
    }
    _fetchCrops();
    _qtyController.addListener(_calculateTotal);
    _costController.addListener(_calculateTotal);
  }

  void _calculateTotal() {
    double qty = double.tryParse(_qtyController.text) ?? 0;
    double cost = double.tryParse(_costController.text) ?? 0;
    setState(() {
      _total = qty * cost;
    });
  }

  @override
  void dispose() {
    _qtyController.removeListener(_calculateTotal);
    _costController.removeListener(_calculateTotal);
    _qtyController.dispose();
    _destController.dispose();
    _costController.dispose();
    super.dispose();
  }

  Future<void> _fetchCrops() async {
    final response = await http.get(Uri.parse('$apiBaseUrl/crops/'));
    if (response.statusCode == 200) setState(() => _crops = json.decode(response.body) ?? []);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.harvest == null ? 'Nueva Cosecha' : 'Editar Cosecha'), backgroundColor: Colors.orange.shade800, foregroundColor: Colors.white),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.orange.shade800, borderRadius: BorderRadius.circular(8)),
                child: const Text('CULTIVO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: _selectedCropId,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                items: _crops.map((c) => DropdownMenuItem(value: c['id'] as int, child: Text(c['crop_name']))).toList(),
                onChanged: (v) => _selectedCropId = v,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                   Expanded(
                     flex: 3,
                     child: Column(
                       crossAxisAlignment: CrossAxisAlignment.start,
                       children: [
                         Container(
                           padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                           decoration: BoxDecoration(color: Colors.orange.shade800, borderRadius: BorderRadius.circular(6)),
                           child: const Text('CANTIDAD', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
                         ),
                         const SizedBox(height: 4),
                         TextFormField(
                           controller: _qtyController, 
                           keyboardType: TextInputType.number, 
                           decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10))
                         ),
                       ],
                     ),
                   ),
                   const SizedBox(width: 8),
                   Expanded(
                     flex: 4,
                     child: Column(
                       crossAxisAlignment: CrossAxisAlignment.start,
                       children: [
                         Container(
                           padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                           decoration: BoxDecoration(color: Colors.orange.shade800, borderRadius: BorderRadius.circular(6)),
                           child: const Text('UNIDAD', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white)),
                         ),
                         const SizedBox(height: 4),
                         DropdownButtonFormField<String>(
                           value: _selectedUnit,
                           isExpanded: true,
                           decoration: const InputDecoration(
                             border: OutlineInputBorder(),
                             contentPadding: EdgeInsets.symmetric(horizontal: 8),
                           ),
                           items: ['Unidad', 'Docena', 'Kg', 'Bolsa'].map((u) => DropdownMenuItem(value: u, child: Text(u, style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis))).toList(),
                           onChanged: (v) => setState(() {
                             _selectedUnit = v!;
                             _calculateTotal();
                           }),
                         ),
                       ],
                     ),
                   ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.orange.shade800, borderRadius: BorderRadius.circular(8)),
                child: const Text('COSTO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _costController, 
                keyboardType: TextInputType.number, 
                decoration: InputDecoration(
                  hintText: 'Costo por $_selectedUnit', 
                  border: const OutlineInputBorder(),
                  prefixText: r'$',
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.orange.shade200)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.orange.shade800, borderRadius: BorderRadius.circular(6)),
                      child: const Text('TOTAL ESTIMADO:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12)),
                    ),
                    Text('\$${_total.toStringAsFixed(0)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.orange)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(controller: _destController, decoration: const InputDecoration(labelText: 'Destino (Venta/Consumo)', border: OutlineInputBorder())),
              const SizedBox(height: 20),
              Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.orange.shade800, borderRadius: BorderRadius.circular(8)),
                child: const Text('CLIENTE / COMPRADOR', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 8),
              TextFormField(controller: _buyerController, decoration: const InputDecoration(border: OutlineInputBorder())),
              const SizedBox(height: 20),
              Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.orange.shade800, borderRadius: BorderRadius.circular(8)),
                child: const Text('MONTO PAGADO (ABONO)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _paidController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Deje vacío si pagó todo'),
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.orange.shade800, foregroundColor: Colors.white),
                  onPressed: () async {
                    if (_selectedCropId == null) return;
                    final url = widget.harvest == null
                        ? '$apiBaseUrl/harvests/'
                        : '$apiBaseUrl/harvests/${widget.harvest!['id']}';
                    final method = widget.harvest == null ? http.post : http.patch;

                    await method(
                      Uri.parse(url),
                      headers: {'Content-Type': 'application/json'},
                      body: json.encode({
                        'crop_id': _selectedCropId,
                        'harvest_date': _date.toIso8601String().split('T')[0],
                        'quantity': double.parse(_qtyController.text),
                        'unit': _selectedUnit,
                        'unit_cost': double.tryParse(_costController.text) ?? 0.0,
                        'destination': _destController.text,
                        'buyer': _buyerController.text,
                        'paid_amount': double.tryParse(_paidController.text) ?? (double.parse(_qtyController.text) * (double.tryParse(_costController.text) ?? 0.0)),
                      }),
                    );
                    Navigator.pop(context, true);
                  },
                  child: const Text('GUARDAR RESULTADOS'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- PANTALLAS DE PERSONAL ---

class StaffPage extends StatefulWidget {
  const StaffPage({super.key});

  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  List<dynamic> workers = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchWorkers();
  }

  Future<void> fetchWorkers() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/workers/'));
      if (response.statusCode == 200) {
        setState(() {
          workers = json.decode(response.body);
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestión de Personal'),
        backgroundColor: Colors.deepPurple.shade700,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : workers.isEmpty
              ? const Center(child: Text("No hay personal registrado", style: TextStyle(fontSize: 20, color: Colors.grey)))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: workers.length,
                  itemBuilder: (context, index) {
                    final w = workers[index];
                    return Card(
                      elevation: 4,
                      margin: const EdgeInsets.only(bottom: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(15),
                        leading: CircleAvatar(
                          backgroundColor: Colors.deepPurple.shade100,
                          radius: 30,
                          child: const Icon(Icons.person, color: Colors.deepPurple, size: 30),
                        ),
                        title: Text(w['name'], style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        subtitle: Text("${w['role']}\nPago: \$${(w['daily_rate'] ?? 0).toStringAsFixed(0)} / día"),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                           final res = await Navigator.push(context, MaterialPageRoute(builder: (context) => WorkerDetailsPage(worker: w)));
                           if (res == true) fetchWorkers();
                        },
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final res = await Navigator.push(context, MaterialPageRoute(builder: (context) => const AddWorkerPage()));
          if (res == true) fetchWorkers();
        },
        label: const Text('AÑADIR TRABAJADOR', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        icon: const Icon(Icons.person_add, color: Colors.white),
        backgroundColor: Colors.deepPurple.shade700,
      ),
    );
  }
}

class AddWorkerPage extends StatefulWidget {
  final Map<String, dynamic>? worker;
  const AddWorkerPage({super.key, this.worker});

  @override
  State<AddWorkerPage> createState() => _AddWorkerPageState();
}

class _AddWorkerPageState extends State<AddWorkerPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _roleController = TextEditingController();
  final _rateController = TextEditingController();
  final _phoneController = TextEditingController();
  String _frequency = 'Semanal';
  String _sector = 'Ganadería';
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.worker != null) {
      _nameController.text = widget.worker!['name'];
      _roleController.text = widget.worker!['role'];
      _rateController.text = widget.worker!['daily_rate'].toString();
      _frequency = widget.worker!['payment_frequency'];
      _sector = widget.worker!['sector'];
      _phoneController.text = widget.worker!['phone'] ?? '';
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final url = widget.worker == null 
        ? '$apiBaseUrl/workers/' 
        : '$apiBaseUrl/workers/${widget.worker!['id']}';
      
      final method = widget.worker == null ? http.post : http.patch;

      await method(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'name': _nameController.text,
          'role': _roleController.text,
          'daily_rate': double.tryParse(_rateController.text) ?? 0.0,
          'payment_frequency': _frequency,
          'sector': _sector,
          'phone': _phoneController.text,
          'status': widget.worker == null ? 'Activo' : widget.worker!['status'],
        }),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al guardar')));
    } finally {
       if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.worker == null ? 'Contratar Personal' : 'Editar Información'), backgroundColor: Colors.deepPurple.shade700, foregroundColor: Colors.white),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.deepPurple.shade700, borderRadius: BorderRadius.circular(8)),
                child: const Text('NOMBRE COMPLETO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 8),
              TextFormField(controller: _nameController, decoration: const InputDecoration(border: OutlineInputBorder())),
              const SizedBox(height: 20),
              Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.deepPurple.shade700, borderRadius: BorderRadius.circular(8)),
                child: const Text('CARGO / LABOR', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 8),
              TextFormField(controller: _roleController, decoration: const InputDecoration(border: OutlineInputBorder())),
              const SizedBox(height: 20),
              Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.deepPurple.shade700, borderRadius: BorderRadius.circular(8)),
                child: const Text('PAGO POR DÍA', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _rateController, 
                keyboardType: TextInputType.number, 
                decoration: const InputDecoration(border: OutlineInputBorder(), prefixText: r'$ ')
              ),
              const SizedBox(height: 20),
              Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.deepPurple.shade700, borderRadius: BorderRadius.circular(8)),
                child: const Text('FRECUENCIA DE PAGO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _frequency,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                items: ['Semanal', 'Quincenal', 'Mensual'].map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
                onChanged: (v) => _frequency = v!,
              ),
              const SizedBox(height: 20),
              Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.deepPurple.shade700, borderRadius: BorderRadius.circular(8)),
                child: const Text('SECTOR', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _sector,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                items: ['Ganadería', 'Agricultura'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                onChanged: (v) => _sector = v!,
              ),
              const SizedBox(height: 20),
              Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.deepPurple.shade700, borderRadius: BorderRadius.circular(8)),
                child: const Text('TELÉFONO / WHATSAPP', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _phoneController, 
                keyboardType: TextInputType.phone, 
                decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Ej: 3001234567')
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple.shade700, foregroundColor: Colors.white),
                  onPressed: _isSaving ? null : _save,
                  child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : Text(widget.worker == null ? 'REGISTRAR TRABAJADOR' : 'GUARDAR CAMBIOS'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class WorkerDetailsPage extends StatefulWidget {
  final Map<String, dynamic> worker;
  const WorkerDetailsPage({super.key, required this.worker});

  @override
  State<WorkerDetailsPage> createState() => _WorkerDetailsPageState();
}

class _WorkerDetailsPageState extends State<WorkerDetailsPage> {
  List<dynamic> logs = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchLogs();
  }

  Future<void> fetchLogs() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/work-logs/?worker_id=${widget.worker['id']}&only_unpaid=true'));
      if (response.statusCode == 200) {
        setState(() {
          logs = json.decode(response.body);
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _deleteWorkLog(int id) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar Registro'),
        content: const Text('¿Eliminar este registro de trabajo?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCELAR')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('ELIMINAR', style: TextStyle(color: Colors.red))),
        ],
      ),
    ) ?? false;

    if (confirm) {
      try {
        final response = await http.delete(Uri.parse('$apiBaseUrl/work-logs/$id'));
        if (response.statusCode == 200) {
          fetchLogs();
        }
      } catch (_) {}
    }
  }

  Future<void> _deleteWorker() async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar Trabajador'),
        content: const Text('¿Está seguro? Se eliminará al trabajador y su bitácora.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCELAR')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('ELIMINAR', style: TextStyle(color: Colors.red))),
        ],
      ),
    ) ?? false;

    if (confirm) {
      try {
        final response = await http.delete(Uri.parse('$apiBaseUrl/workers/${widget.worker['id']}'));
        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Trabajador eliminado')));
          Navigator.pop(context, true);
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al eliminar')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    double totalDue = (logs.length * (widget.worker['daily_rate'] ?? 0.0)).toDouble();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.worker['name']), 
        backgroundColor: Colors.deepPurple.shade700, 
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () async {
              final res = await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => AddWorkerPage(worker: widget.worker)),
              );
              if (res == true) Navigator.pop(context, true);
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _deleteWorker,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.deepPurple.shade700,
              borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('DÍAS TRABAJADOS: ${logs.length}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white70)),
                Text('PAGO ACUMULADO: \$${totalDue.toStringAsFixed(0)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: Tooltip(
                        message: 'Registrar toda la semana con el mismo horario',
                        child: ElevatedButton.icon(
                          onPressed: () async {
                             final res = await Navigator.push(context, MaterialPageRoute(builder: (context) => AddWeeklyWorkLogPage(worker: widget.worker)));
                             if (res == true) fetchLogs();
                          },
                          icon: const Icon(Icons.date_range, color: Colors.deepPurple),
                          label: const Text('SEMANAL', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepPurple, fontSize: 13)),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.white, elevation: 2, padding: const EdgeInsets.symmetric(vertical: 12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: logs.isEmpty 
                            ? () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('No hay días trabajados pendientes por cobrar.', style: TextStyle(fontWeight: FontWeight.bold)),
                                    backgroundColor: Colors.orange,
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            : () async {
                                final paid = await Navigator.push(context, MaterialPageRoute(builder: (context) => PaymentReceiptPage(worker: widget.worker, logs: logs, total: totalDue)));
                                if (paid == true) fetchLogs();
                              },
                        icon: Icon(Icons.receipt_long, color: logs.isEmpty ? Colors.grey : Colors.green),
                        label: Text('COBRAR', style: TextStyle(fontWeight: FontWeight.bold, color: logs.isEmpty ? Colors.grey : Colors.green, fontSize: 13)),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.white, elevation: logs.isEmpty ? 0 : 2, padding: const EdgeInsets.symmetric(vertical: 12)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _showPaymentHistory(context),
                        icon: const Icon(Icons.history, color: Colors.blueGrey),
                        label: const Text('HISTOR.', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey, fontSize: 13)),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.white, elevation: 2, padding: const EdgeInsets.symmetric(vertical: 12)),
                      ),
                    )
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: isLoading
              ? const Center(child: CircularProgressIndicator())
              : logs.isEmpty
                  ? const Center(child: Text("No hay registros de trabajo"))
                  : ListView.builder(
                      itemCount: logs.length,
                      itemBuilder: (context, index) {
                        final log = logs[index];
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                          child: ListTile(
                            leading: const Icon(Icons.calendar_today, color: Colors.deepPurple),
                            title: Text('Fecha: ${log['date']}'),
                            subtitle: Text('Horario: ${log['start_time']} - ${log['end_time']}\nLabores: ${log['duties']}'),
                            trailing: PopupMenuButton<String>(
                              onSelected: (val) async {
                                if (val == 'edit') {
                                  final res = await Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (context) => AddWorkLogPage(worker: widget.worker, workLog: log)),
                                  );
                                  if (res == true) fetchLogs();
                                } else if (val == 'delete') {
                                  _deleteWorkLog(log['id']);
                                }
                              },
                              itemBuilder: (ctx) => [
                                const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit), title: Text('Editar'))),
                                const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete, color: Colors.red), title: Text('Eliminar', style: TextStyle(color: Colors.red)))),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final res = await Navigator.push(context, MaterialPageRoute(builder: (context) => AddWorkLogPage(worker: widget.worker)));
          if (res == true) fetchLogs();
        },
        label: const Text('REGISTRAR JORNADA', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepPurple)),
        icon: const Icon(Icons.add_task, color: Colors.deepPurple),
        backgroundColor: Colors.white,
      ),
    );
  }

  void _showPaymentHistory(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (context) => PaymentHistoryPage(worker: widget.worker)));
  }
}

class AddWorkLogPage extends StatefulWidget {
  final Map<String, dynamic> worker;
  final Map<String, dynamic>? workLog;
  const AddWorkLogPage({super.key, required this.worker, this.workLog});

  @override
  State<AddWorkLogPage> createState() => _AddWorkLogPageState();
}

class _AddWorkLogPageState extends State<AddWorkLogPage> {
  final _dutiesController = TextEditingController();
  final _startController = TextEditingController(text: '08:00');
  final _endController = TextEditingController(text: '17:00');
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    if (widget.workLog != null) {
      _dutiesController.text = widget.workLog!['duties'] ?? '';
      _startController.text = widget.workLog!['start_time'] ?? '08:00';
      _endController.text = widget.workLog!['end_time'] ?? '17:00';
      _date = DateTime.parse(widget.workLog!['date']);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.workLog == null ? 'Registrar Jornada' : 'Editar Jornada'), backgroundColor: Colors.deepPurple, foregroundColor: Colors.white),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Column(
          children: [
            Container(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: Colors.deepPurple, borderRadius: BorderRadius.circular(8)),
              child: const Text('FECHA DE TRABAJO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(DateFormat('yyyy-MM-dd').format(_date), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              trailing: const Icon(Icons.calendar_month, color: Colors.deepPurple, size: 30),
              onTap: () async {
                final p = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2023), lastDate: DateTime.now());
                if (p != null) setState(() => _date = p);
              },
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Colors.deepPurple, borderRadius: BorderRadius.circular(6)),
                        child: const Text('HORA INICIO', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                      const SizedBox(height: 4),
                      TextFormField(controller: _startController, decoration: const InputDecoration(border: OutlineInputBorder())),
                    ],
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Colors.deepPurple, borderRadius: BorderRadius.circular(6)),
                        child: const Text('HORA SALIDA', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                      const SizedBox(height: 4),
                      TextFormField(controller: _endController, decoration: const InputDecoration(border: OutlineInputBorder())),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: Colors.deepPurple, borderRadius: BorderRadius.circular(8)),
              child: const Text('LABORES REALIZADAS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
            const SizedBox(height: 8),
            TextFormField(controller: _dutiesController, maxLines: 3, decoration: const InputDecoration(border: OutlineInputBorder())),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 60,
              child: ElevatedButton(
                onPressed: () async {
                  final url = widget.workLog == null
                      ? '$apiBaseUrl/work-logs/'
                      : '$apiBaseUrl/work-logs/${widget.workLog!['id']}';
                  final method = widget.workLog == null ? http.post : http.patch;

                  await method(
                    Uri.parse(url),
                    headers: {'Content-Type': 'application/json'},
                    body: json.encode({
                      'worker_id': widget.worker['id'],
                      'date': DateFormat('yyyy-MM-dd').format(_date),
                      'start_time': _startController.text,
                      'end_time': _endController.text,
                      'duties': _dutiesController.text,
                      'calculated_cost': widget.worker['daily_rate'],
                    }),
                  );
                  Navigator.pop(context, true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white, 
                  foregroundColor: Colors.deepPurple,
                  elevation: 4,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                ),
                child: const Text('GUARDAR JORNADA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AddWeeklyWorkLogPage extends StatefulWidget {
  final Map<String, dynamic> worker;
  const AddWeeklyWorkLogPage({super.key, required this.worker});

  @override
  State<AddWeeklyWorkLogPage> createState() => _AddWeeklyWorkLogPageState();
}

class _AddWeeklyWorkLogPageState extends State<AddWeeklyWorkLogPage> {
  final _dutiesController = TextEditingController();
  final _startController = TextEditingController(text: '08:00');
  final _endController = TextEditingController(text: '17:00');
  DateTime _startDate = DateTime.now().subtract(Duration(days: DateTime.now().weekday - 1));
  DateTime _endDate = DateTime.now();
  bool _isSaving = false;

  @override
  Widget build(BuildContext context) {
    int days = _endDate.difference(_startDate).inDays + 1;
    if (days < 0) days = 0;
    double weeklyTotal = (days * (widget.worker['daily_rate'] ?? 0.0)).toDouble();

    return Scaffold(
      appBar: AppBar(title: const Text('Registro Semanal'), backgroundColor: Colors.deepPurple, foregroundColor: Colors.white),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: Colors.deepPurple.shade50, borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.deepPurple.shade200)),
              child: Column(
                children: [
                  const Text("RESUMEN DE SEMANA", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepPurple)),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Días a registrar:"),
                      Text("$days", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Pago Total:"),
                      Text("\$${weeklyTotal.toStringAsFixed(0)}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 22, color: Colors.green)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('FECHA INICIO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(DateFormat('yyyy-MM-dd').format(_startDate)),
                        trailing: const Icon(Icons.calendar_today, size: 20),
                        onTap: () async {
                          final p = await showDatePicker(context: context, initialDate: _startDate, firstDate: DateTime(2023), lastDate: DateTime.now());
                          if (p != null) setState(() => _startDate = p);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('FECHA FIN', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(DateFormat('yyyy-MM-dd').format(_endDate)),
                        trailing: const Icon(Icons.calendar_today, size: 20),
                        onTap: () async {
                          final p = await showDatePicker(context: context, initialDate: _endDate, firstDate: _startDate, lastDate: DateTime.now());
                          if (p != null) setState(() => _endDate = p);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('HORA INICIO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      TextFormField(controller: _startController, decoration: const InputDecoration(hintText: '08:00')),
                    ],
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('HORA SALIDA', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      TextFormField(controller: _endController, decoration: const InputDecoration(hintText: '17:00')),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Align(alignment: Alignment.centerLeft, child: Text('LABORES (PARA TODOS LOS DÍAS)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
            const SizedBox(height: 8),
            TextFormField(controller: _dutiesController, maxLines: 3, decoration: const InputDecoration(border: OutlineInputBorder())),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 60,
              child: ElevatedButton(
                onPressed: _isSaving ? null : () async {
                  if (days <= 0) return;
                  setState(() => _isSaving = true);
                  
                  List<String> dates = [];
                  for (int i = 0; i < days; i++) {
                    dates.add(DateFormat('yyyy-MM-dd').format(_startDate.add(Duration(days: i))));
                  }

                  try {
                    final double dailyRate = (widget.worker['daily_rate'] ?? 0.0).toDouble();
                    final res = await http.post(
                      Uri.parse('$apiBaseUrl/work-logs/batch/'),
                      headers: {'Content-Type': 'application/json'},
                      body: json.encode({
                        'worker_id': widget.worker['id'],
                        'dates': dates,
                        'start_time': _startController.text,
                        'end_time': _endController.text,
                        'duties': _dutiesController.text,
                        'calculated_cost': dailyRate,
                      }),
                    );
                    if (res.statusCode == 200) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registros creados correctamente'), backgroundColor: Colors.green));
                        Navigator.pop(context, true);
                      }
                    } else {
                       throw Exception("Server Error ${res.statusCode}: ${res.body}");
                    }
                  } catch (e) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                  } finally {
                    if (mounted) setState(() => _isSaving = false);
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white, elevation: 4, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text('REGISTRAR RANGO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PaymentReceiptPage extends StatefulWidget {
  final Map<String, dynamic> worker;
  final List<dynamic> logs;
  final double total;
  final Map<String, dynamic>? isHistory; // If present, it's viewing an old receipt

  const PaymentReceiptPage({
    super.key, 
    required this.worker, 
    required this.logs, 
    required this.total,
    this.isHistory,
  });

  @override
  State<PaymentReceiptPage> createState() => _PaymentReceiptPageState();
}

class _PaymentReceiptPageState extends State<PaymentReceiptPage> {
  String _signatureData = "";
  bool _isSaving = false;
  bool _isSaved = false;


  @override
  void initState() {
    super.initState();
    if (widget.isHistory != null) {
      _signatureData = widget.isHistory!['signature_data'] ?? "";
      _isSaved = true; // If it's history, it's already saved
    }
  }

  Future<void> _savePayment() async {
    if (_signatureData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Por favor, el trabajador debe firmar el recibo')));
      return;
    }

    setState(() => _isSaving = true);
    try {
      await http.post(
        Uri.parse('$apiBaseUrl/payroll/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'worker_id': widget.worker['id'],
          'amount': widget.total,
          'payment_date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
          'signature_data': _signatureData,
          'log_ids': widget.logs.map((l) => l['id']).join(','),
        }),
      );
      if (mounted) {
        setState(() {
          _isSaved = true;
          _isSaving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pago guardado exitosamente'), backgroundColor: Colors.green));
        // We no longer pop immediately to allow sharing
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al guardar el pago')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<Uint8List> _generatePdfBytes() async {
    final worker = widget.worker;
    final logs = widget.logs;
    final total = widget.total;
    final paymentDate = DateFormat('yyyy-MM-dd').format(DateTime.now());

    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (pw.Context ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Column(
                  children: [
                    pw.Text('AGROSOFT', style: pw.TextStyle(fontSize: 28, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 4),
                    pw.Text('COMPROBANTE DE PAGO', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 4),
                    pw.Text('Fecha: $paymentDate', style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey600)),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Divider(thickness: 2),
              pw.SizedBox(height: 10),
              pw.Text('DATOS DEL TRABAJADOR', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.blueGrey)),
              pw.SizedBox(height: 8),
              pw.Text('Nombre: ${_InvoiceUtility._removeAccents(worker["name"])}', style: const pw.TextStyle(fontSize: 14)),
              pw.Text('Cargo: ${_InvoiceUtility._removeAccents(worker["role"] ?? "")}', style: const pw.TextStyle(fontSize: 14)),
              pw.Text('Pago Base: \$${(worker["daily_rate"] ?? 0).round()} / dia', style: const pw.TextStyle(fontSize: 14)),
              pw.SizedBox(height: 10),
              pw.Divider(),
              pw.SizedBox(height: 10),
              pw.Text('DETALLE DE JORNADAS', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.blueGrey)),
              pw.SizedBox(height: 8),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300),
                columnWidths: {0: const pw.FlexColumnWidth(3), 1: const pw.FlexColumnWidth(2), 2: const pw.FlexColumnWidth(1)},
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
                    children: [
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Fecha', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Horario', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Monto', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white))),
                    ],
                  ),
                  ...logs.map((log) => pw.TableRow(
                    children: [
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('${log["date"]}', style: const pw.TextStyle(fontSize: 11))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('${log["start_time"]} - ${log["end_time"]}', style: const pw.TextStyle(fontSize: 11))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('\$${(worker["daily_rate"] ?? 0).round()}', style: const pw.TextStyle(fontSize: 11))),
                    ],
                  )),
                ],
              ),
              pw.SizedBox(height: 20),
              pw.Divider(thickness: 2),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('TOTAL PAGADO:', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                  pw.Text('\$${total.toStringAsFixed(0)}', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: PdfColors.green800)),
                ],
              ),
              pw.SizedBox(height: 40),
              pw.Text('Firma del Trabajador:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.blueGrey)),
              pw.SizedBox(height: 10),
              pw.Container(
                height: 100,
                child: pw.CustomPaint(
                  size: const PdfPoint(300, 100),
                  painter: (PdfGraphics canvas, PdfPoint size) {
                    final signaturePoints = _decodePoints(_signatureData);
                    double minX = double.infinity;
                    double maxX = double.negativeInfinity;
                    double minY = double.infinity;
                    double maxY = double.negativeInfinity;
                    int pointCount = 0;

                    for (final p in signaturePoints) {
                      if (p != null) {
                        if (p.dx < minX) minX = p.dx;
                        if (p.dx > maxX) maxX = p.dx;
                        if (p.dy < minY) minY = p.dy;
                        if (p.dy > maxY) maxY = p.dy;
                        pointCount++;
                      }
                    }

                    if (pointCount == 0) return;

                    final sigW = maxX - minX;
                    final sigH = maxY - minY;
                    final actualW = sigW == 0 ? 1.0 : sigW;
                    final actualH = sigH == 0 ? 1.0 : sigH;

                    final scaleX = size.x / actualW;
                    final scaleY = size.y / actualH;
                    final scale = (scaleX < scaleY ? scaleX : scaleY) * 0.9; // 90% del área para mejor visualización
                    
                    final offsetX = (size.x - (sigW * scale)) / 2;
                    final offsetY = (size.y - (sigH * scale)) / 2;

                    canvas.setColor(PdfColors.black);
                    canvas.setLineWidth(2.0);
                    
                    for (int i = 0; i < signaturePoints.length - 1; i++) {
                      if (signaturePoints[i] != null && signaturePoints[i + 1] != null) {
                        final p1 = signaturePoints[i]!;
                        final p2 = signaturePoints[i + 1]!;

                        final x1 = (p1.dx - minX) * scale + offsetX;
                        // Invertimos usando maxY ya que el PDF dibuja Y hacia arriba
                        final y1 = (maxY - p1.dy) * scale + offsetY;
                        
                        final x2 = (p2.dx - minX) * scale + offsetX;
                        final y2 = (maxY - p2.dy) * scale + offsetY;

                        canvas.drawLine(x1, y1, x2, y2);
                      }
                    }
                    canvas.strokePath();
                  },
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Container(height: 1, color: PdfColors.black),
              pw.SizedBox(height: 4),
              pw.Center(child: pw.Text('${worker["name"]}', style: const pw.TextStyle(fontSize: 12))),
              pw.SizedBox(height: 30),
              pw.Center(child: pw.Text('Generado por Agrosoft - $paymentDate', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey500))),
            ],
          );
        },
      ),
    );

    return await pdf.save();
  }

  Future<void> _downloadPdf() async {
    final bytes = await _generatePdfBytes();
    final paymentDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
    
    if (kIsWeb) {
      final blob = html.Blob([bytes], 'application/pdf');
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', 'comprobante_${widget.worker["name"]}_$paymentDate.pdf')
        ..click();
      html.Url.revokeObjectUrl(url);
    } else {
      await Printing.sharePdf(bytes: bytes, filename: 'comprobante_${widget.worker["name"]}_$paymentDate.pdf');
    }
  }

  Future<void> _shareOnWhatsapp() async {
    final worker = widget.worker;
    final total = widget.total;
    final paymentDate = DateFormat('yyyy-MM-dd').format(DateTime.now());

    // 1. Obtener los bytes del PDF
    final bytes = await _generatePdfBytes();

    // 2. Intentar usar Share nativo si es móvil, o descargar en PC
    if (kIsWeb) {
      final blob = html.Blob([bytes], 'application/pdf');
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', 'comprobante_${worker["name"]}_$paymentDate.pdf')
        ..click();
      html.Url.revokeObjectUrl(url);
    } else {
      await Printing.sharePdf(bytes: bytes, filename: 'comprobante_${worker["name"]}_$paymentDate.pdf');
    }

    // 3. Abrir WhatsApp con el mensaje base
    String phone = worker['phone'] ?? '';
    phone = phone.replaceAll(RegExp(r'\D'), '');
    if (!phone.startsWith('57') && phone.length == 10) {
      phone = '57$phone';
    }

    final message = '''
*AGROSOFT - COMPROBANTE DE PAGO*
Hola ${worker['name']},
Te envío tu comprobante de pago del $paymentDate por un total de \$${total.toStringAsFixed(0)}.
_(Te adjuntaré el documento PDF firmado a continuación)_
''';

    final encodedMessage = Uri.encodeComponent(message);
    final whatsappUrl = "https://wa.me/$phone?text=$encodedMessage";
    
    final uri = Uri.parse(whatsappUrl);
    try {
        if (await url_launcher.canLaunchUrl(uri)) {
          await url_launcher.launchUrl(uri, mode: url_launcher.LaunchMode.externalApplication);
        } else {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo abrir WhatsApp')));
        }
    } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al intentar abrir WhatsApp')));
    }
  }


  List<Offset?> _decodePoints(String? data) {
    if (data == null || data == "" || data == "null") return [];
    try {
      final List<dynamic> list = jsonDecode(data);
      return list.map((e) {
        if (e == null) return null;
        return Offset((e['x'] as int).toDouble(), (e['y'] as int).toDouble());
      }).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Confirmar Pago'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
             if (_isSaved && widget.isHistory == null) {
                Navigator.pop(context, true);
             } else {
                Navigator.pop(context);
             }
          },
        ),
      ),
      body: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (_isSaved && widget.isHistory == null) {
            Navigator.pop(context, true);
          } else {
            Navigator.pop(context);
          }
        },
        child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Icon(Icons.check_circle_outline, size: 80, color: Colors.green),
            const SizedBox(height: 10),
            Text('Total a Pagar', style: TextStyle(fontSize: 16, color: Colors.grey.shade600)),
            Text('\$${widget.total.toStringAsFixed(0)}', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.deepPurple)),
            const SizedBox(height: 20),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Detalle de Jornadas a Pagar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: widget.logs.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final log = widget.logs[index];
                  return ListTile(
                    dense: true,
                    title: Text('${log["date"]}'),
                    subtitle: Text('${log["start_time"]} a ${log["end_time"]}'),
                    trailing: Text('\$${(widget.worker["daily_rate"] ?? 0).round()}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.deepPurple)),
                  );
                },
              ),
            ),
            const SizedBox(height: 30),
            if (widget.isHistory == null) ...[
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Firma del Trabajador', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              const SizedBox(height: 10),
              Container(
                height: 150,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade400),
                  borderRadius: BorderRadius.circular(10),
                  color: Colors.grey.shade50,
                ),
                child: SignaturePad(
                  onChanged: (val) {
                    if (!_isSaved) {
                      setState(() => _signatureData = val);
                    }
                  },
                ),
              ),
              const SizedBox(height: 20),
            ] else if (_signatureData.isNotEmpty) ...[
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Firma Registrada', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              const SizedBox(height: 10),
              Container(
                height: 150,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade400),
                  borderRadius: BorderRadius.circular(10),
                  color: Colors.grey.shade50,
                ),
                child: CustomPaint(
                  painter: SignaturePainter(points: _decodePoints(_signatureData)),
                  size: Size.infinite,
                ),
              ),
              const SizedBox(height: 20),
            ],
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      if (_isSaved && widget.isHistory == null) {
                        Navigator.pop(context, true); // Retornar true si se guardo
                      } else {
                        Navigator.pop(context); // Solo volver
                      }
                    },
                    icon: Icon(_isSaved || widget.isHistory != null ? Icons.arrow_back : Icons.cancel),
                    label: Text(_isSaved || widget.isHistory != null ? 'VOLVER' : 'CANCELAR'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey.shade300,
                      foregroundColor: Colors.black87,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
                if (!_isSaved && widget.isHistory == null) ...[
                  const SizedBox(width: 15),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isSaving ? null : _savePayment,
                      icon: _isSaving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save),
                      label: Text(_isSaving ? 'GUARDANDO...' : 'GUARDAR'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _downloadPdf,
              icon: const Icon(Icons.picture_as_pdf, color: Colors.red),
              label: const Text('Descargar PDF', style: TextStyle(color: Colors.red)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.red),
                padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
              ),
            ),
            if (_isSaved || widget.isHistory != null) ...[
              const SizedBox(height: 15),
              ElevatedButton.icon(
                onPressed: _shareOnWhatsapp,
                icon: const FaIcon(FontAwesomeIcons.whatsapp, color: Colors.white),
                label: const Text('Compartir Comprobante'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade600,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
  }
}

class SignaturePad extends StatefulWidget {
  final Function(String) onChanged;
  const SignaturePad({super.key, required this.onChanged});

  @override
  State<SignaturePad> createState() => _SignaturePadState();
}

class _SignaturePadState extends State<SignaturePad> {
  List<Offset?> points = [];

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanUpdate: (details) {
        setState(() {
          RenderBox renderBox = context.findRenderObject() as RenderBox;
          points.add(renderBox.globalToLocal(details.globalPosition));
        });
      },
      onPanEnd: (details) {
        points.add(null);
        // Aquí simplificamos la firma a una cadena de puntos para guardarla
        // En una app real usaríamos dart:ui para convertir a imagen, 
        // pero para esta demo guardamos los trazos como JSON string
        widget.onChanged(jsonEncode(points.map((p) => p == null ? null : {'x': p.dx.toInt(), 'y': p.dy.toInt()}).toList()));
      },
      child: CustomPaint(
        painter: SignaturePainter(points: points),
        size: Size.infinite,
      ),
    );
  }
}

class SignaturePainter extends CustomPainter {
  final List<Offset?> points;
  SignaturePainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    Paint paint = Paint()
      ..color = Colors.black
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.0;

    for (int i = 0; i < points.length - 1; i++) {
      if (points[i] != null && points[i + 1] != null) {
        canvas.drawLine(points[i]!, points[i + 1]!, paint);
      }
    }
  }

  @override
  bool shouldRepaint(SignaturePainter oldDelegate) => true;
}

class PaymentHistoryPage extends StatefulWidget {
  final Map<String, dynamic> worker;
  const PaymentHistoryPage({super.key, required this.worker});

  @override
  State<PaymentHistoryPage> createState() => _PaymentHistoryPageState();
}

class _PaymentHistoryPageState extends State<PaymentHistoryPage> {
  List<dynamic> history = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchHistory();
  }

  Future<void> fetchHistory() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/payroll/?worker_id=${widget.worker['id']}'));
      if (response.statusCode == 200) {
        setState(() {
          history = json.decode(response.body);
          isLoading = false;
        });
      }
    } catch (_) {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Historial: ${widget.worker['name']}'), backgroundColor: Colors.blueGrey.shade800, foregroundColor: Colors.white),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : history.isEmpty
              ? const Center(child: Text("No hay pagos registrados"))
              : ListView.builder(
                  padding: const EdgeInsets.all(15),
                  itemCount: history.length,
                  itemBuilder: (context, index) {
                    final p = history[index];
                    return Card(
                      child: ListTile(
                        onTap: () {
                           // Ver recibo completo
                           Navigator.push(context, MaterialPageRoute(builder: (context) => PaymentReceiptPage(
                             worker: widget.worker, 
                             logs: const [], // No tenemos los logs guardados en detalle aquí, pero mostramos el total
                             total: (p['amount'] as num).toDouble(),
                             isHistory: p,
                           )));
                        },
                        leading: const Icon(Icons.paid, color: Colors.green),
                        title: Text('Pago de \$${(p['amount'] ?? 0).toStringAsFixed(0)}'),
                        subtitle: Text('Fecha: ${p['payment_date']}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              onPressed: () => _confirmDelete(p['id']),
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  Future<void> _confirmDelete(int id) async {
    final res = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar registro?'),
        content: const Text('Esta acción eliminará este recibo del historial.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCELAR')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('ELIMINAR', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (res == true) {
      try {
        await http.delete(Uri.parse('$apiBaseUrl/payroll/$id'));
        fetchHistory();
      } catch (_) {}
    }
  }

  List<Offset?> _decodePoints(String? data) {
    if (data == null || data == "null") return [];
    try {
      List<dynamic> list = jsonDecode(data);
      return list.map((e) {
        if (e == null) return null;
        return Offset((e['x'] as int).toDouble(), (e['y'] as int).toDouble());
      }).toList();
    } catch (_) {
      return [];
    }
  }
}


class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  Future<void> _handleLogin() async {
    setState(() => _isLoading = true);
    
    // Simulación de Login para demostración o conexión real
    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': _usernameController.text,
          'password': _passwordController.text,
        }),
      );

      if (response.statusCode == 200) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomePage()),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Usuario o contraseña incorrectos'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      // Si el servidor no responde, permitimos entrar con admin/admin para pruebas si es local
      if (_usernameController.text == 'admin' && _passwordController.text == 'admin') {
         Navigator.pushReplacement(
           context,
           MaterialPageRoute(builder: (context) => const HomePage()),
         );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error de conexión con el servidor'), backgroundColor: Colors.orange),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9), Color(0xFFBBDEFB)],
          ),
        ),
        child: SingleChildScrollView(
          child: Container(
            constraints: BoxConstraints(
              minHeight: MediaQuery.of(context).size.height,
            ),
            padding: const EdgeInsets.all(30),
            alignment: Alignment.center,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset('assets/logo.png', height: 180),
                const SizedBox(height: 20),
                Text(
                  'Agrosoft',
                  style: GoogleFonts.poppins(
                    fontSize: 48,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E5648),
                    letterSpacing: 1.5,
                  ),
                ),
                const Text(
                  'Gestión Agropecuaria Inteligente',
                  style: TextStyle(color: Colors.black54, fontSize: 16),
                ),
                const SizedBox(height: 50),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(25),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.all(30),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.7),
                          borderRadius: BorderRadius.circular(25),
                          border: Border.all(color: Colors.white.withOpacity(0.5)),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'INICIAR SESIÓN',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E5648),
                              ),
                            ),
                            const SizedBox(height: 30),
                            TextField(
                              controller: _usernameController,
                              decoration: InputDecoration(
                                labelText: 'Usuario',
                                prefixIcon: const Icon(Icons.person),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                                filled: true,
                                fillColor: Colors.white54,
                              ),
                            ),
                            const SizedBox(height: 20),
                            TextField(
                              controller: _passwordController,
                              obscureText: true,
                              decoration: InputDecoration(
                                labelText: 'Contraseña',
                                prefixIcon: const Icon(Icons.lock),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                                filled: true,
                                fillColor: Colors.white54,
                              ),
                            ),
                            const SizedBox(height: 30),
                            SizedBox(
                              width: double.infinity,
                              height: 60,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _handleLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1E5648),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                  elevation: 5,
                                ),
                                child: _isLoading 
                                  ? const CircularProgressIndicator(color: Colors.white)
                                  : const Text('ENTRAR', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EditAnimalPage extends StatefulWidget {
  final Map<String, dynamic> animal;
  const EditAnimalPage({super.key, required this.animal});

  @override
  State<EditAnimalPage> createState() => _EditAnimalPageState();
}

class _EditAnimalPageState extends State<EditAnimalPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _tagController;
  late TextEditingController _ageController;
  String? _selectedBreed;
  DateTime? _selectedDate;
  late String _gender;
  late String _category;
  bool _isSaving = false;

  final List<String> _cowBreeds = ['Holstein', 'Jersey', 'Angus', 'Brahman', 'Gyrolando', 'Gyr', 'Simmental', 'Pardo Suizo', 'Normando', 'Cebú', 'Mestizo', 'Otra'];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.animal['name']);
    _tagController = TextEditingController(text: widget.animal['tag_id']);
    _ageController = TextEditingController(text: widget.animal['age']?.toString() ?? '');
    _selectedBreed = widget.animal['breed'];
    if (widget.animal['birth_date'] != null) {
      _selectedDate = DateTime.tryParse(widget.animal['birth_date']);
    }
    _gender = widget.animal['gender'] ?? 'Hembra';
    _category = widget.animal['category'] ?? 'Ternera';
  }

  Future<void> _updateAnimal() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final response = await http.patch(
        Uri.parse('$apiBaseUrl/animals/${widget.animal['id']}'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'tag_id': _tagController.text,
          'name': _nameController.text,
          'breed': _selectedBreed,
          'birth_date': _selectedDate?.toIso8601String().split('T')[0],
          'age': _ageController.text.isNotEmpty ? int.tryParse(_ageController.text) : null,
          'gender': _gender,
          'category': _category,
        }),
      );

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('¡Datos actualizados!'), backgroundColor: Colors.green));
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al conectar con el servidor')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Editar Información'),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Modificar datos generales:', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 25),
              TextFormField(
                controller: _tagController,
                decoration: const InputDecoration(labelText: 'Número de Chapeta (ID)', border: OutlineInputBorder()),
                style: const TextStyle(fontSize: 20),
                validator: (v) => v!.isEmpty ? 'Requerido' : null,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Nombre o Apodo', border: OutlineInputBorder()),
                style: const TextStyle(fontSize: 20),
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                value: _selectedBreed,
                decoration: const InputDecoration(labelText: 'Raza', border: OutlineInputBorder()),
                items: _cowBreeds.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                onChanged: (v) => setState(() => _selectedBreed = v),
              ),
              const SizedBox(height: 25),
              const Text('Sexo:', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              Row(
                children: [
                  Radio(value: 'Hembra', groupValue: _gender, onChanged: (v) => setState(() => _gender = v.toString())),
                  const Text('Hembra', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 20),
                  Radio(value: 'Macho', groupValue: _gender, onChanged: (v) => setState(() => _gender = v.toString())),
                  const Text('Macho', style: TextStyle(fontSize: 18)),
                ],
              ),
              const SizedBox(height: 20),
              const Text('Categoría:', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                style: const TextStyle(fontSize: 18),
                items: ['Ternera', 'Novilla', 'Vaca', 'Toro'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() => _category = v!),
              ),
              const SizedBox(height: 25),
              TextFormField(
                controller: _ageController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Edad (meses)', border: OutlineInputBorder()),
                style: const TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 25),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fecha de Nacimiento:', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                subtitle: Text(_selectedDate == null ? 'No seleccionada' : DateFormat('dd/MM/yyyy').format(_selectedDate!), style: const TextStyle(fontSize: 18)),
                trailing: const Icon(Icons.calendar_today, color: Colors.green, size: 30),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate ?? DateTime.now(),
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) setState(() => _selectedDate = picked);
                },
              ),
              SizedBox(
                width: double.infinity,
                height: 70,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade800,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: _isSaving ? null : _updateAnimal,
                  child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text('ACTUALIZAR DATOS', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class AnimalDetailPage extends StatefulWidget {
  final Map<String, dynamic> animal;
  const AnimalDetailPage({super.key, required this.animal});

  @override
  State<AnimalDetailPage> createState() => _AnimalDetailPageState();
}

class _AnimalDetailPageState extends State<AnimalDetailPage> {
  List<dynamic> _reproductiveHistory = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchReproductiveHistory();
  }

  Future<void> _fetchReproductiveHistory() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/inseminations/?animal_id=${widget.animal['id']}'));
      if (response.statusCode == 200) {
        if (mounted) {
          setState(() {
            _reproductiveHistory = json.decode(response.body);
            _isLoading = false;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final animal = widget.animal;
    final currentPregnancy = _reproductiveHistory.where((ins) => ins['status'] == 'Confirmada (Cargada)').toList();
    final successfulBirths = _reproductiveHistory.where((ins) => ins['status'] == 'Parto Exitoso').toList();

    return Scaffold(
      appBar: AppBar(title: Text(animal['name'] ?? 'Detalle de Animal'), backgroundColor: Colors.green.shade700, foregroundColor: Colors.white),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator()) 
        : SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('ID/Chapeta: ${animal['tag_id'] ?? 'S/N'}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Text('Raza: ${animal['breed'] ?? 'Mestizo'}', style: const TextStyle(fontSize: 18)),
                Text('Categoría: ${animal['category'] ?? 'Ternera'}', style: const TextStyle(fontSize: 18)),
                Text('Estado: ${animal['status'] ?? 'Activo'}', style: const TextStyle(fontSize: 18)),
                const Divider(height: 40),
                ElevatedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => EditAnimalPage(animal: animal))),
                  icon: const Icon(Icons.edit, color: Colors.white),
                  label: const Text('EDITAR INFORMACIÓN', style: TextStyle(color: Colors.white)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade700, padding: const EdgeInsets.symmetric(vertical: 15)),
                ),
                const SizedBox(height: 15),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const VaccinesPage()));
                  },
                  icon: const Icon(Icons.medical_services, color: Colors.white),
                  label: const Text('HISTORIAL DE SALUD (VACUNAS)', style: TextStyle(color: Colors.white)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700, padding: const EdgeInsets.symmetric(vertical: 15)),
                ),
                
                if (currentPregnancy.isNotEmpty || successfulBirths.isNotEmpty) ...[
                  const Divider(height: 40),
                  const Text('Historial Reproductivo', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 15),
                ],

                // Gestación Actual
                if (currentPregnancy.isNotEmpty) ...[
                  const Text('Gestación Actual', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.pink)),
                  const SizedBox(height: 10),
                  ...currentPregnancy.map((ins) => Card(
                    color: Colors.pink.shade50,
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const FaIcon(FontAwesomeIcons.baby, color: Colors.pink),
                      title: const Text('Confirmada (Cargada)', style: TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('Toro: ${ins['bull_breed']}\nParto Estimado: ${ins['estimated_birth_date'] ?? 'N/D'}'),
                    ),
                  )),
                  const SizedBox(height: 15),
                ],

                // Historial de Crías
                if (successfulBirths.isNotEmpty) ...[
                  const Text('Crías Anteriores (Partos Exitosos)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.orange)),
                  const SizedBox(height: 10),
                  ...successfulBirths.map((ins) => Card(
                    color: Colors.orange.shade50,
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const Icon(Icons.cake, color: Colors.orange),
                      title: const Text('Parto Exitoso', style: TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('Toro Padrillo: ${ins['bull_breed']}\nFecha Inseminación: ${ins['date'] ?? 'N/D'}'),
                    ),
                  )),
                ],
              ],
            ),
          ),
    );
  }
}

class _HealthAlertsSection extends StatefulWidget {
  const _HealthAlertsSection({super.key});

  @override
  State<_HealthAlertsSection> createState() => _HealthAlertsSectionState();
}

class _HealthAlertsSectionState extends State<_HealthAlertsSection> {
  List<dynamic> healthAlerts = [];
  List<dynamic> fertAlerts = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchAlerts();
  }

  Future<void> _fetchAlerts() async {
    try {
      final hRes = await http.get(Uri.parse('$apiBaseUrl/health-alerts/?days=7'));
      final fRes = await http.get(Uri.parse('$apiBaseUrl/fertilization-alerts/?days=7'));
      
      if (mounted) {
        setState(() {
          if (hRes.statusCode == 200) healthAlerts = json.decode(hRes.body) ?? [];
          if (fRes.statusCode == 200) fertAlerts = json.decode(fRes.body) ?? [];
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    List<Widget> alertWidgets = [];

    for (var a in healthAlerts) {
      alertWidgets.add(_AlertItem(
        title: "Salud: ${a['treatment_name']}",
        subtitle: "Animal: ${a['animal_name']} (${a['animal_tag']}) - ${a['next_due_date']}",
        icon: FontAwesomeIcons.briefcaseMedical,
        color: Colors.red,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const VaccinesPage())),
      ));
    }

    for (var a in fertAlerts) {
      alertWidgets.add(_AlertItem(
        title: "Fumigación: ${a['crop_name']}",
        subtitle: "Producto: ${a['fertilizer_name']} - ${a['next_due_date']}",
        icon: FontAwesomeIcons.flask,
        color: Colors.teal,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const FertilizationsPage())),
      ));
    }

    if (!isLoading && alertWidgets.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Text(
            'PRÓXIMAS ACTIVIDADES (7 DÍAS)',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF2C3E50),
            ),
          ),
        ),
        SizedBox(
          height: 100,
          child: isLoading 
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 15),
                children: alertWidgets,
              ),
        ),
      ],
    );
  }
}

class _PendingPaymentsSection extends StatefulWidget {
  const _PendingPaymentsSection({super.key});

  @override
  State<_PendingPaymentsSection> createState() => _PendingPaymentsSectionState();
}

class _PendingPaymentsSectionState extends State<_PendingPaymentsSection> {
  List<dynamic> pendingSales = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchPending();
  }

  Future<void> _fetchPending() async {
    try {
      final sRes = await http.get(Uri.parse('$apiBaseUrl/sales/'));
      final hRes = await http.get(Uri.parse('$apiBaseUrl/harvests/'));
      
      if (mounted) {
        List<dynamic> allData = [];
        if (sRes.statusCode == 200) allData.addAll(json.decode(sRes.body));
        if (hRes.statusCode == 200) allData.addAll(json.decode(hRes.body));

        setState(() {
          pendingSales = allData.where((item) {
            final double price = (item['price'] ?? item['unit_cost'] ?? 0.0).toDouble();
            final double total = (item['quantity'] * price).toDouble();
            final double paid = (item['paid_amount'] ?? total).toDouble();
            return (total - paid) > 0.1;
          }).toList();
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!isLoading && pendingSales.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Text(
            'CUENTAS POR COBRAR',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.red.shade900,
            ),
          ),
        ),
        SizedBox(
          height: 100,
          child: isLoading 
            ? const Center(child: CircularProgressIndicator())
            : ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 15),
                itemCount: pendingSales.length,
                itemBuilder: (context, index) {
                  final item = pendingSales[index];
                  final double price = (item['price'] ?? item['unit_cost'] ?? 0.0).toDouble();
                  final double total = (item['quantity'] * price).toDouble();
                  final double paid = (item['paid_amount'] ?? total).toDouble();
                  final double balance = total - paid;
                  final String buyer = item['buyer'] ?? 'Cliente';
                  final String type = item['type'] ?? 'Cosecha';

                  return _AlertItem(
                    title: "Cobro: \$${balance.toStringAsFixed(0)}",
                    subtitle: "$buyer - $type",
                    icon: FontAwesomeIcons.moneyBillWave,
                    color: Colors.orange.shade800,
                    onTap: () {
                       if (item.containsKey('type') && item['type'] == 'Leche') {
                         Navigator.push(context, MaterialPageRoute(builder: (context) => const MilkSalesPage()));
                       } else if (item.containsKey('type')) {
                         Navigator.push(context, MaterialPageRoute(builder: (context) => SalesPage(initialIndex: item['sector'] == 'Ganadería' ? 0 : 1)));
                       } else {
                         Navigator.push(context, MaterialPageRoute(builder: (context) => const HarvestsPage()));
                       }
                    },
                  );
                },
              ),
        ),
      ],
    );
  }
}

class _AlertItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final dynamic icon;
  final Color color;
  final VoidCallback onTap;

  const _AlertItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 320,
      margin: const EdgeInsets.only(right: 15),
      child: Card(
        elevation: 4,
        shadowColor: color.withOpacity(0.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withOpacity(0.1),
                  child: FaIcon(icon, color: color, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(subtitle, style: TextStyle(color: Colors.grey.shade600, fontSize: 11), maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}



class _MultiCropSelectorDialog extends StatefulWidget {
  final List<dynamic> allCrops;
  final List<int> initialSelected;

  const _MultiCropSelectorDialog({
    required this.allCrops,
    required this.initialSelected,
  });

  @override
  State<_MultiCropSelectorDialog> createState() => _MultiCropSelectorDialogState();
}

class _MultiCropSelectorDialogState extends State<_MultiCropSelectorDialog> {
  late List<int> _tempSelected;

  @override
  void initState() {
    super.initState();
    _tempSelected = List.from(widget.initialSelected);
  }

  @override
  Widget build(BuildContext context) {
    bool allSelected = _tempSelected.length == widget.allCrops.length;

    return AlertDialog(
      title: const Text('Seleccionar Cultivos'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CheckboxListTile(
              title: const Text('TODOS LOS CULTIVOS', style: TextStyle(fontWeight: FontWeight.bold)),
              value: allSelected,
              onChanged: (v) {
                setState(() {
                  if (v == true) {
                    _tempSelected = widget.allCrops.map((c) => c['id'] as int).toList();
                  } else {
                    _tempSelected = [];
                  }
                });
              },
            ),
            const Divider(),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: widget.allCrops.length,
                itemBuilder: (ctx, i) {
                  final crop = widget.allCrops[i];
                  final id = crop['id'] as int;
                  return CheckboxListTile(
                    title: Text(crop['crop_name']),
                    value: _tempSelected.contains(id),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _tempSelected.add(id);
                        } else {
                          _tempSelected.remove(id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCELAR')),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _tempSelected),
          child: const Text('ACEPTAR'),
        ),
      ],
    );
  }
}
