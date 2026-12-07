
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'dart:typed_data';

class ReportScreen extends StatefulWidget {
  final List<Map<String, dynamic>> places;
  final Map<String, int> userRatings;
  final int totalPlaces;
  final DateTime? departureDate;
  final DateTime? returnDate;

  const ReportScreen({
    super.key,
    required this.places,
    required this.userRatings,
    required this.totalPlaces,
    this.departureDate,
    this.returnDate,
  });

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  String formatDate(DateTime? date) {
    if (date == null) return 'Not selected';

    return '${date.day}/${date.month}/${date.year}';
  }

  Future<Uint8List> generatePdf() async {
    final pdf = pw.Document();

    final districtCounts = <String, int>{};
    final categoryCounts = <String, int>{};

    for (final place in widget.places) {
      final district = place['district']?.toString() ?? 'Unknown';
      final category = place['category']?.toString() ?? 'Unknown';

      districtCounts[district] = (districtCounts[district] ?? 0) + 1;
      categoryCounts[category] = (categoryCounts[category] ?? 0) + 1;
    }

    final ratings = widget.userRatings.values.toList();

    final averageRating = ratings.isEmpty
        ? 'No ratings yet'
        : (ratings.reduce((a, b) => a + b) / ratings.length)
            .toStringAsFixed(1);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          return [
            pw.Text(
              'TripPilot - Tourist Report',
              style: pw.TextStyle(
                fontSize: 24,
                fontWeight: pw.FontWeight.bold,
              ),
            ),

            pw.SizedBox(height: 8),

            pw.Text('Generated on: ${formatDate(DateTime.now())}'),

            pw.Divider(),

            pw.SizedBox(height: 12),

            pw.Text(
              'Tourist Places Summary',
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),

            pw.SizedBox(height: 8),

            pw.Text('Total places in database: ${widget.totalPlaces}'),
            pw.Text(
              'Places included in this report: ${widget.places.length}',
            ),

            pw.SizedBox(height: 16),

            pw.Text(
              'District Summary (Current Page)',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),

            ...districtCounts.entries.map(
              (entry) => pw.Text('${entry.key}: ${entry.value} places'),
            ),

            pw.SizedBox(height: 12),

            pw.Text(
              'Category Summary (Current Page)',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),

            ...categoryCounts.entries.map(
              (entry) => pw.Text('${entry.key}: ${entry.value} places'),
            ),

            pw.SizedBox(height: 20),

            pw.Text(
              'Tourist Places Details',
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),

            pw.SizedBox(height: 10),

            if (widget.places.isEmpty)
              pw.Text('No tourist places are currently loaded.')
            else
              pw.TableHelper.fromTextArray(
                headers: ['Place', 'District', 'Category', 'Entry Fee'],
                data: widget.places.map((place) {
                  return [
                    place['name']?.toString() ?? 'N/A',
                    place['district']?.toString() ?? 'N/A',
                    place['category']?.toString() ?? 'N/A',
                    place['entryFee']?.toString() ?? 'N/A',
                  ];
                }).toList(),
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.teal100,
                ),
                cellAlignment: pw.Alignment.centerLeft,
                cellStyle: const pw.TextStyle(fontSize: 9),
              ),

            pw.SizedBox(height: 20),

            pw.Text(
              'User Rating Summary',
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),

            pw.SizedBox(height: 8),

            pw.Text('Total rated places: ${ratings.length}'),
            pw.Text('Average rating: $averageRating'),

            if (widget.userRatings.isNotEmpty) ...[
              pw.SizedBox(height: 8),
              ...widget.userRatings.entries.map(
                (entry) => pw.Text(
                  '${entry.key}: ${entry.value}/5 stars',
                ),
              ),
            ],

            pw.SizedBox(height: 20),

            pw.Text(
              'Trip Date Summary',
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),

            pw.SizedBox(height: 8),

            pw.Text(
              'Departure Date: ${formatDate(widget.departureDate)}',
            ),

            pw.Text(
              'Return Date: ${formatDate(widget.returnDate)}',
            ),

            pw.SizedBox(height: 30),

            pw.Divider(),

            pw.Center(
              child: pw.Text(
                'Generated by TripPilot',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ),
          ];
        },
      ),
    );

   return Uint8List.fromList(await pdf.save());
  }

  Future<void> previewPdf() async {
    final bytes = await generatePdf();

    await Printing.layoutPdf(
      onLayout: (format) async => bytes,
    );
  }

  Future<void> sharePdf() async {
    final bytes = await generatePdf();

    await Printing.sharePdf(
      bytes: bytes,
      filename: 'trippilot_report.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('TripPilot Reports'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),

      body: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.picture_as_pdf,
              size: 65,
              color: Colors.teal,
            ),

            const SizedBox(height: 16),

            const Text(
              'Tourist Report Generator',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            const Text(
              'Generate a PDF report containing tourist places, '
              'ratings and trip date information.',
            ),

            const SizedBox(height: 24),

            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.place,
                  color: Colors.teal,
                ),
                title: const Text('Total Tourist Places'),
                trailing: Text('${widget.totalPlaces}'),
              ),
            ),

            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.star,
                  color: Colors.orange,
                ),
                title: const Text('Rated Places'),
                trailing: Text('${widget.userRatings.length}'),
              ),
            ),

            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.calendar_month,
                  color: Colors.teal,
                ),
                title: const Text('Departure Date'),
                trailing: Text(formatDate(widget.departureDate)),
              ),
            ),

            const Spacer(),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: previewPdf,
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Preview / Print PDF'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(16),
                ),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: sharePdf,
                icon: const Icon(Icons.share),
                label: const Text('Share PDF Report'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
