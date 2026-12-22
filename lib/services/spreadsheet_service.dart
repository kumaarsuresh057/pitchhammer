import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../models/auction_room.dart';
import '../models/player.dart';
import '../models/player_role.dart';

const _uuid = Uuid();

class ImportResult {
  final List<Player> players;
  final int skippedRows;
  final String fileName;

  const ImportResult({
    required this.players,
    required this.skippedRows,
    required this.fileName,
  });
}

class SpreadsheetService {
  static String _sanitizeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]+'), '_').trim();
    return cleaned.isEmpty ? 'pitchhammer_auction' : cleaned;
  }

  static String _sanitizeSheetName(String raw, Set<String> used) {
    var base = raw.replaceAll(RegExp(r'[\[\]\*\?\/\\:]'), ' ').trim();
    if (base.isEmpty) base = 'Team';
    if (base.length > 28) base = base.substring(0, 28);
    var name = base;
    int counter = 2;
    while (used.contains(name.toLowerCase())) {
      final suffix = ' $counter';
      name = '${base.substring(0, base.length > 31 - suffix.length ? 31 - suffix.length : base.length)}$suffix';
      counter++;
    }
    used.add(name.toLowerCase());
    return name;
  }

  /// Generates an Excel (.xlsx) workbook with Summary, All Squads, Unsold,
  /// and an individual sheet per team, then opens the share sheet.
  static Future<String> exportSquadsToExcel(AuctionRoom room) async {
    final workbook = Excel.createExcel();
    final usedNames = <String>{};

    // Rename default sheet to Summary
    final defaultSheet = workbook.getDefaultSheet() ?? 'Sheet1';
    final summaryName = _sanitizeSheetName('Summary', usedNames);
    if (defaultSheet != summaryName) {
      workbook.rename(defaultSheet, summaryName);
    }

    final headerStyle = CellStyle(
      bold: true,
      backgroundColorHex: ExcelColor.fromHexString('#121C30'),
      fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
    );

    void appendHeader(Sheet sheet, List<String> headers) {
      sheet.appendRow(headers.map((h) => TextCellValue(h)).toList());
      for (int c = 0; c < headers.length; c++) {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0)).cellStyle = headerStyle;
      }
    }

    // 1. Summary sheet
    final summary = workbook[summaryName];
    appendHeader(summary, [
      'Team',
      'Short',
      'Owner',
      'Starting Credits',
      'Spent',
      'Remaining',
      'Squad Count',
      'Target Size',
      'BAT',
      'WK',
      'AR',
      'BOWL',
      'Status',
    ]);

    for (final snap in room.teamSnapshots) {
      final status = snap.isFull ? 'Complete' : '${snap.remainingSlots} slot(s) left';
      summary.appendRow([
        TextCellValue(snap.team.name),
        TextCellValue(snap.team.shortName),
        TextCellValue(snap.team.ownerName ?? ''),
        IntCellValue(snap.team.startingCredits),
        IntCellValue(snap.spent),
        IntCellValue(snap.remainingCredits),
        IntCellValue(snap.count),
        IntCellValue(room.squadSize),
        IntCellValue(snap.roleCounts[PlayerRole.batsman] ?? 0),
        IntCellValue(snap.roleCounts[PlayerRole.wicketKeeper] ?? 0),
        IntCellValue(snap.roleCounts[PlayerRole.allRounder] ?? 0),
        IntCellValue(snap.roleCounts[PlayerRole.bowler] ?? 0),
        TextCellValue(status),
      ]);
    }

    // 2. All Squads flat sheet
    final allName = _sanitizeSheetName('All Squads', usedNames);
    final allSheet = workbook[allName];
    appendHeader(allSheet, [
      'Team',
      'Short',
      'Player Name',
      'Role',
      'Base Price',
      'Sold Price',
      'Tag / Style',
      'Notes',
    ]);
    for (final snap in room.teamSnapshots) {
      for (final p in snap.squad) {
        allSheet.appendRow([
          TextCellValue(snap.team.name),
          TextCellValue(snap.team.shortName),
          TextCellValue(p.name),
          TextCellValue(p.role.code),
          IntCellValue(p.basePrice),
          IntCellValue(p.soldPrice ?? 0),
          TextCellValue(p.tag),
          TextCellValue(p.notes),
        ]);
      }
    }

    // 3. Individual team sheets
    for (final snap in room.teamSnapshots) {
      final sheetName = _sanitizeSheetName(snap.team.name, usedNames);
      final sheet = workbook[sheetName];
      appendHeader(sheet, [
        '#',
        'Player Name',
        'Role',
        'Base Price',
        'Sold Price',
        'Tag / Style',
      ]);
      for (int i = 0; i < snap.squad.length; i++) {
        final p = snap.squad[i];
        sheet.appendRow([
          IntCellValue(i + 1),
          TextCellValue(p.name),
          TextCellValue(p.role.label),
          IntCellValue(p.basePrice),
          IntCellValue(p.soldPrice ?? 0),
          TextCellValue(p.tag),
        ]);
      }
      sheet.appendRow([
        TextCellValue(''),
        TextCellValue('TOTAL SPENT'),
        TextCellValue('${snap.count}/${room.squadSize}'),
        TextCellValue(''),
        IntCellValue(snap.spent),
        TextCellValue('Remaining: ${snap.remainingCredits} cr'),
      ]);
    }

    // 4. Unsold & Pending sheet
    final unsoldName = _sanitizeSheetName('Unsold & Pending', usedNames);
    final unsoldSheet = workbook[unsoldName];
    appendHeader(unsoldSheet, ['Player Name', 'Role', 'Base Price', 'Status', 'Tag / Style']);
    for (final p in room.players.where((p) => p.status != PlayerStatus.sold)) {
      unsoldSheet.appendRow([
        TextCellValue(p.name),
        TextCellValue(p.role.code),
        IntCellValue(p.basePrice),
        TextCellValue(p.status.label),
        TextCellValue(p.tag),
      ]);
    }

    final bytes = workbook.encode();
    if (bytes == null) throw StateError('Failed to encode Excel workbook.');

    final dir = await getTemporaryDirectory();
    final fileName = '${_sanitizeFileName(room.name)}_squads_${room.code}.xlsx';
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')],
        subject: '${room.name} — Final Squads (Excel)',
        text: 'Final cricket auction squads exported from PitchHammer (Room ${room.code}).',
      ),
    );
    return file.path;
  }

  /// Generates a clean CSV file of all squads + unsold players and opens the share sheet.
  static Future<String> exportSquadsToCsv(AuctionRoom room) async {
    final rows = <List<dynamic>>[
      ['Team', 'Team Code', 'Player Name', 'Role', 'Status', 'Base Price', 'Sold Price', 'Tag', 'Notes'],
    ];

    for (final snap in room.teamSnapshots) {
      for (final p in snap.squad) {
        rows.add([
          snap.team.name,
          snap.team.shortName,
          p.name,
          p.role.code,
          'Sold',
          p.basePrice,
          p.soldPrice ?? 0,
          p.tag,
          p.notes,
        ]);
      }
    }

    for (final p in room.players.where((p) => p.status != PlayerStatus.sold)) {
      rows.add([
        '',
        '',
        p.name,
        p.role.code,
        p.status.label,
        p.basePrice,
        '',
        p.tag,
        p.notes,
      ]);
    }

    final content = csv.encode(rows);
    final dir = await getTemporaryDirectory();
    final fileName = '${_sanitizeFileName(room.name)}_squads_${room.code}.csv';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(content, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: '${room.name} — Final Squads (CSV)',
        text: 'Final cricket auction squads CSV exported from PitchHammer (Room ${room.code}).',
      ),
    );
    return file.path;
  }

  /// Shares a ready-to-fill CSV template for bulk importing players.
  static Future<void> shareImportTemplate({int defaultBasePrice = 20}) async {
    final rows = <List<dynamic>>[
      ['Name', 'Role', 'BasePrice', 'Tag', 'Notes'],
      ['Rohit Sample', 'BAT', defaultBasePrice * 2, 'RHB • Opener', 'Captain material'],
      ['Rahul Keeper', 'WK', defaultBasePrice, 'WK • RHB', ''],
      ['Hardik Allrounder', 'AR', defaultBasePrice * 3, 'Fast • RHB', ''],
      ['Jasprit Pace', 'BOWL', defaultBasePrice * 3, 'Express Pace', 'Death overs'],
    ];
    final content = csv.encode(rows);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/pitchhammer_players_template.csv');
    await file.writeAsString(content, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: 'PitchHammer Player Import Template',
        text: 'Columns: Name, Role (BAT/WK/AR/BOWL), BasePrice, Tag, Notes',
      ),
    );
  }

  /// Opens file picker and parses players from a `.csv` or `.xlsx` file.
  static Future<ImportResult?> pickAndParsePlayers({required int defaultBasePrice}) async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Import Players (CSV or Excel)',
      type: FileType.custom,
      allowedExtensions: const ['csv', 'xlsx'],
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    final ext = (picked.extension ?? '').toLowerCase().replaceAll('.', '');

    if (ext == 'xlsx') {
      return _parseExcelBytes(bytes, picked.name, defaultBasePrice);
    } else {
      return _parseCsvBytes(bytes, picked.name, defaultBasePrice);
    }
  }

  static ImportResult _parseCsvBytes(Uint8List bytes, String fileName, int defaultBasePrice) {
    final text = utf8.decode(bytes, allowMalformed: true);
    final rows = csv.decode(text);
    return _rowsToPlayers(
      rows.map((r) => r.map((c) => c?.toString() ?? '').toList()).toList(),
      fileName,
      defaultBasePrice,
    );
  }

  static ImportResult _parseExcelBytes(Uint8List bytes, String fileName, int defaultBasePrice) {
    final workbook = Excel.decodeBytes(bytes);
    if (workbook.tables.isEmpty) {
      return ImportResult(players: const [], skippedRows: 0, fileName: fileName);
    }
    final firstSheet = workbook.tables.values.first;
    final rows = firstSheet.rows
        .map((row) => row.map((cell) => cell?.value?.toString() ?? '').toList())
        .toList();
    return _rowsToPlayers(rows, fileName, defaultBasePrice);
  }

  static ImportResult _rowsToPlayers(
    List<List<String>> rows,
    String fileName,
    int defaultBasePrice,
  ) {
    if (rows.isEmpty) {
      return ImportResult(players: const [], skippedRows: 0, fileName: fileName);
    }

    int nameIdx = 0;
    int roleIdx = 1;
    int baseIdx = 2;
    int tagIdx = 3;
    int notesIdx = 4;
    int startRow = 0;

    final firstRow = rows.first.map((s) => s.trim().toLowerCase()).toList();
    final looksLikeHeader = firstRow.any((c) =>
        c == 'name' || c == 'player' || c == 'player name' || c == 'role' || c == 'baseprice' || c == 'base price');

    if (looksLikeHeader) {
      startRow = 1;
      for (int i = 0; i < firstRow.length; i++) {
        final col = firstRow[i].replaceAll('_', ' ').trim();
        if (col == 'name' || col == 'player' || col == 'player name') nameIdx = i;
        if (col == 'role' || col == 'position' || col == 'category') roleIdx = i;
        if (col.contains('base') || col.contains('price')) baseIdx = i;
        if (col.contains('tag') || col.contains('style') || col.contains('country')) tagIdx = i;
        if (col.contains('note')) notesIdx = i;
      }
    }

    final parsed = <Player>[];
    int skipped = 0;

    for (int r = startRow; r < rows.length; r++) {
      final row = rows[r];
      String cellAt(int i) => i >= 0 && i < row.length ? row[i].trim() : '';

      final name = cellAt(nameIdx);
      if (name.isEmpty) {
        skipped++;
        continue;
      }
      final roleRaw = cellAt(roleIdx);
      final priceRaw = cellAt(baseIdx).replaceAll(RegExp(r'[^0-9]'), '');
      final basePrice = int.tryParse(priceRaw) ?? defaultBasePrice;
      final tag = cellAt(tagIdx);
      final notes = cellAt(notesIdx);

      parsed.add(Player(
        id: _uuid.v4(),
        name: name,
        role: PlayerRole.fromString(roleRaw),
        basePrice: basePrice > 0 ? basePrice : defaultBasePrice,
        tag: tag,
        notes: notes,
        auctionOrder: parsed.length,
      ));
    }

    return ImportResult(players: parsed, skippedRows: skipped, fileName: fileName);
  }
}
