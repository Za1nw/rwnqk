import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';

/// بطاقة مواصفات المنتج ومحتوى الوصف التفصيلي.
/// تدعم عرض نصوص الـ HTML بنفس تنسيقها (العناوين، الخط العريض/المائل، الألوان، القوائم، الجداول، الاقتباسات)
/// بالإضافة إلى النصوص العادية المنظمة، مع الحفاظ على ثيم التطبيق ودعم RTL.
class ProductSpecificationsCard extends StatefulWidget {
  final String description;

  const ProductSpecificationsCard({super.key, required this.description});

  @override
  State<ProductSpecificationsCard> createState() =>
      _ProductSpecificationsCardState();
}

class _ProductSpecificationsCardState extends State<ProductSpecificationsCard> {
  bool _isTextExpanded = false;

  static final RegExp _htmlTagRegex = RegExp(r'<[a-zA-Z][^>]*>');
  static final RegExp _citationArtifactRegex = RegExp(
    r'\s*\[cite(?:\s*:\s*[^\]]+)?\]',
    caseSensitive: false,
  );

  bool get _hasHtml => _htmlTagRegex.hasMatch(widget.description);

  String _decodeEntities(String input) {
    return input
        .replaceAll(_citationArtifactRegex, '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&#039;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&rlm;', '')
        .replaceAll('&lrm;', '')
        .replaceAll('&ndash;', '–')
        .replaceAll('&mdash;', '—');
  }

  String _cleanPlainText(String html) {
    if (html.isEmpty) return '';
    return _decodeEntities(
      html
          .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
          .replaceAll(RegExp(r'</li>', caseSensitive: false), '\n')
          .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
          .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n\n')
          .replaceAll(RegExp(r'<[^>]*>'), ''),
    ).replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }

  List<_SpecLineItem> _parseSpecificationLines(String text) {
    final lines = text.split('\n');
    final List<_SpecLineItem> items = [];

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      if (line.startsWith('•') ||
          line.startsWith('-') ||
          line.startsWith('*')) {
        final content = line.substring(1).trim();
        if (content.isNotEmpty) {
          items.add(_SpecLineItem(type: _SpecLineType.bullet, text: content));
          continue;
        }
      }

      final colonIndex = line.contains(':')
          ? line.indexOf(':')
          : line.indexOf('：');
      if (colonIndex > 0 && colonIndex < line.length - 1) {
        final key = line.substring(0, colonIndex).trim();
        final value = line.substring(colonIndex + 1).trim();
        if (key.length <= 35 && !key.contains('http') && value.isNotEmpty) {
          items.add(
            _SpecLineItem(type: _SpecLineType.keyValue, key: key, value: value),
          );
          continue;
        }
      }

      items.add(_SpecLineItem(type: _SpecLineType.paragraph, text: line));
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final isHtml = _hasHtml;
    final cleanDesc = _cleanPlainText(widget.description);
    final specItems = isHtml
        ? const <_SpecLineItem>[]
        : _parseSpecificationLines(cleanDesc);
    final htmlBlocks = isHtml
        ? _HtmlBlockParser.parse(widget.description, _decodeEntities)
        : const <_HtmlBlock>[];

    final isEmpty = isHtml ? htmlBlocks.isEmpty : specItems.isEmpty;
    final canCollapseLong = isHtml
        ? (htmlBlocks.length > 4 || cleanDesc.length > 220)
        : (specItems.length > 5 || cleanDesc.length > 220);

    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.border),
        boxShadow: context.isDark
            ? const []
            : [
                BoxShadow(
                  color: context.shadow.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: context.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.format_list_bulleted_rounded,
                    color: context.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    Tk.productDetailsSpecifications.tr,
                    style: TextStyle(
                      color: context.foreground,
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 0.7,
            color: context.border.withValues(alpha: 0.35),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: isEmpty
                ? Text(
                    'لا توجد مواصفات إضافية لهذا المنتج.',
                    style: TextStyle(
                      color: context.mutedForeground,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isHtml)
                        _HtmlBlocksRenderer(
                          blocks: _isTextExpanded
                              ? htmlBlocks
                              : htmlBlocks.take(4).toList(),
                        )
                      else
                        _buildSpecificationsContent(context, specItems),
                      if (canCollapseLong) ...[
                        const SizedBox(height: 10),
                        InkWell(
                          onTap: () => setState(
                            () => _isTextExpanded = !_isTextExpanded,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 4,
                              horizontal: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _isTextExpanded
                                      ? Tk.productDetailsReadLess.tr
                                      : Tk.productDetailsReadMore.tr,
                                  style: TextStyle(
                                    color: context.primary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  _isTextExpanded
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  color: context.primary,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecificationsContent(
    BuildContext context,
    List<_SpecLineItem> items,
  ) {
    final displayedItems = _isTextExpanded ? items : items.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: displayedItems.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;

        switch (item.type) {
          case _SpecLineType.keyValue:
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: index.isEven ? context.background : context.card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: context.border.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 110,
                      child: Text(
                        item.key ?? '',
                        style: TextStyle(
                          color: context.mutedForeground,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.value ?? '',
                        style: TextStyle(
                          color: context.foreground,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );

          case _SpecLineType.bullet:
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: context.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.text ?? '',
                      style: TextStyle(
                        color: context.foreground.withValues(alpha: 0.90),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            );

          case _SpecLineType.paragraph:
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                item.text ?? '',
                style: TextStyle(
                  color: context.foreground.withValues(alpha: 0.88),
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            );
        }
      }).toList(),
    );
  }
}

enum _SpecLineType { keyValue, bullet, paragraph }

class _SpecLineItem {
  final _SpecLineType type;
  final String? key;
  final String? value;
  final String? text;

  const _SpecLineItem({required this.type, this.key, this.value, this.text});
}

// =============================================================================
// عارض HTML خفيف مدمج (بدون حزم خارجية) يدعم العناوين والأنماط والقوائم والجداول
// =============================================================================

enum _HtmlBlockKind { heading, paragraph, listItem, blockquote, hr, table }

class _HtmlBlock {
  final _HtmlBlockKind kind;
  final int level; // 1..6 للعناوين، أو فهرس للقوائم المرتبة
  final bool ordered;
  final String html;
  final TextAlign? align;
  final List<List<({bool isHeader, String html})>> tableRows;

  const _HtmlBlock({
    required this.kind,
    this.level = 0,
    this.ordered = false,
    this.html = '',
    this.align,
    this.tableRows = const [],
  });
}

class _HtmlBlockParser {
  static final RegExp _blockRegex = RegExp(
    r'<(h[1-6]|p|div|blockquote|ul|ol|table|hr)\b([^>]*)>(.*?)</\1>|<hr\b[^>]*/?>',
    caseSensitive: false,
    dotAll: true,
  );

  static final RegExp _liRegex = RegExp(
    r'<li\b([^>]*)>(.*?)</li>',
    caseSensitive: false,
    dotAll: true,
  );

  static final RegExp _trRegex = RegExp(
    r'<tr\b[^>]*>(.*?)</tr>',
    caseSensitive: false,
    dotAll: true,
  );

  static final RegExp _cellRegex = RegExp(
    r'<(th|td)\b[^>]*>(.*?)</\1>',
    caseSensitive: false,
    dotAll: true,
  );

  static TextAlign? _parseAlign(String attrs) {
    final lower = attrs.toLowerCase();
    if (lower.contains('text-align:center') ||
        lower.contains('text-align: center') ||
        lower.contains('align="center"')) {
      return TextAlign.center;
    }
    if (lower.contains('text-align:left') ||
        lower.contains('text-align: left') ||
        lower.contains('align="left"')) {
      return TextAlign.left;
    }
    if (lower.contains('text-align:right') ||
        lower.contains('text-align: right') ||
        lower.contains('align="right"')) {
      return TextAlign.right;
    }
    return null;
  }

  static List<_HtmlBlock> parse(
    String rawHtml,
    String Function(String) decode,
  ) {
    final blocks = <_HtmlBlock>[];
    var lastEnd = 0;

    for (final match in _blockRegex.allMatches(rawHtml)) {
      if (match.start > lastEnd) {
        final trailing = rawHtml.substring(lastEnd, match.start).trim();
        if (trailing.isNotEmpty) {
          blocks.add(
            _HtmlBlock(kind: _HtmlBlockKind.paragraph, html: decode(trailing)),
          );
        }
      }
      lastEnd = match.end;

      final tag = match.group(1)?.toLowerCase();
      if (tag == null || tag == 'hr') {
        blocks.add(const _HtmlBlock(kind: _HtmlBlockKind.hr));
        continue;
      }

      final attrs = match.group(2) ?? '';
      final inner = match.group(3) ?? '';
      final align = _parseAlign(attrs);

      if (tag.startsWith('h') && tag.length == 2) {
        final lvl = int.tryParse(tag[1]) ?? 3;
        blocks.add(
          _HtmlBlock(
            kind: _HtmlBlockKind.heading,
            level: lvl,
            html: decode(inner),
            align: align,
          ),
        );
      } else if (tag == 'ul' || tag == 'ol') {
        final ordered = tag == 'ol';
        var idx = 1;
        for (final li in _liRegex.allMatches(inner)) {
          blocks.add(
            _HtmlBlock(
              kind: _HtmlBlockKind.listItem,
              ordered: ordered,
              level: idx++,
              html: decode(li.group(2) ?? ''),
            ),
          );
        }
      } else if (tag == 'blockquote') {
        blocks.add(
          _HtmlBlock(
            kind: _HtmlBlockKind.blockquote,
            html: decode(inner),
            align: align,
          ),
        );
      } else if (tag == 'table') {
        final rows = <List<({bool isHeader, String html})>>[];
        for (final tr in _trRegex.allMatches(inner)) {
          final cells = <({bool isHeader, String html})>[];
          for (final cell in _cellRegex.allMatches(tr.group(1) ?? '')) {
            final cellTag = (cell.group(1) ?? 'td').toLowerCase();
            cells.add((
              isHeader: cellTag == 'th',
              html: decode(cell.group(2) ?? ''),
            ));
          }
          if (cells.isNotEmpty) rows.add(cells);
        }
        if (rows.isNotEmpty) {
          blocks.add(_HtmlBlock(kind: _HtmlBlockKind.table, tableRows: rows));
        }
      } else {
        // <p> or <div>
        if (inner.trim().isNotEmpty) {
          blocks.add(
            _HtmlBlock(
              kind: _HtmlBlockKind.paragraph,
              html: decode(inner),
              align: align,
            ),
          );
        }
      }
    }

    if (lastEnd < rawHtml.length) {
      final tail = rawHtml.substring(lastEnd).trim();
      if (tail.isNotEmpty) {
        blocks.add(
          _HtmlBlock(kind: _HtmlBlockKind.paragraph, html: decode(tail)),
        );
      }
    }

    return blocks;
  }
}

class _HtmlBlocksRenderer extends StatelessWidget {
  final List<_HtmlBlock> blocks;
  const _HtmlBlocksRenderer({required this.blocks});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: blocks.map((block) => _buildBlock(context, block)).toList(),
    );
  }

  Widget _buildBlock(BuildContext context, _HtmlBlock block) {
    final baseStyle = TextStyle(
      color: context.foreground.withValues(alpha: 0.90),
      fontSize: 13.5,
      height: 1.6,
      fontWeight: FontWeight.w500,
    );

    switch (block.kind) {
      case _HtmlBlockKind.hr:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Divider(
            height: 1,
            color: context.border.withValues(alpha: 0.45),
          ),
        );

      case _HtmlBlockKind.heading:
        final fontSize = switch (block.level) {
          1 => 18.5,
          2 => 17.0,
          3 => 15.5,
          _ => 14.5,
        };
        return Padding(
          padding: const EdgeInsets.only(bottom: 8, top: 4),
          child: Text.rich(
            _InlineHtmlParser.toSpan(
              block.html,
              baseStyle.copyWith(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                color: context.foreground,
                height: 1.35,
              ),
              context.primary,
            ),
            textAlign: block.align ?? TextAlign.start,
          ),
        );

      case _HtmlBlockKind.listItem:
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (block.ordered)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8, top: 2),
                  child: Text(
                    '${block.level}.',
                    style: TextStyle(
                      color: context.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                )
              else
                Container(
                  margin: const EdgeInsetsDirectional.only(top: 7, end: 10),
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: context.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              Expanded(
                child: Text.rich(
                  _InlineHtmlParser.toSpan(
                    block.html,
                    baseStyle,
                    context.primary,
                  ),
                ),
              ),
            ],
          ),
        );

      case _HtmlBlockKind.blockquote:
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: context.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border(
              right: Directionality.of(context) == TextDirection.rtl
                  ? BorderSide(color: context.primary, width: 3)
                  : BorderSide.none,
              left: Directionality.of(context) == TextDirection.ltr
                  ? BorderSide(color: context.primary, width: 3)
                  : BorderSide.none,
            ),
          ),
          child: Text.rich(
            _InlineHtmlParser.toSpan(
              block.html,
              baseStyle.copyWith(fontStyle: FontStyle.italic),
              context.primary,
            ),
            textAlign: block.align ?? TextAlign.start,
          ),
        );

      case _HtmlBlockKind.table:
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              border: TableBorder.all(
                color: context.border.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              children: block.tableRows.map((row) {
                return TableRow(
                  decoration: row.any((c) => c.isHeader)
                      ? BoxDecoration(
                          color: context.primary.withValues(alpha: 0.09),
                        )
                      : null,
                  children: row.map((cell) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Text.rich(
                        _InlineHtmlParser.toSpan(
                          cell.html,
                          baseStyle.copyWith(
                            fontSize: 12.5,
                            fontWeight: cell.isHeader
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                          context.primary,
                        ),
                      ),
                    );
                  }).toList(),
                );
              }).toList(),
            ),
          ),
        );

      case _HtmlBlockKind.paragraph:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text.rich(
            _InlineHtmlParser.toSpan(block.html, baseStyle, context.primary),
            textAlign: block.align ?? TextAlign.start,
          ),
        );
    }
  }
}

class _InlineHtmlParser {
  static final RegExp _tokenRegex = RegExp(
    r'<br\s*/?>|<(/?)(b|strong|i|em|u|s|del|strike|code|span|a|font)\b([^>]*)>',
    caseSensitive: false,
  );

  static TextSpan toSpan(String html, TextStyle baseStyle, Color linkColor) {
    final normalized = html.replaceAll(RegExp(r'\s+'), ' ');
    final stack = <TextStyle>[baseStyle];
    final children = <InlineSpan>[];
    var lastIndex = 0;

    for (final match in _tokenRegex.allMatches(normalized)) {
      if (match.start > lastIndex) {
        final chunk = _stripUnknownTags(
          normalized.substring(lastIndex, match.start),
        );
        if (chunk.isNotEmpty) {
          children.add(TextSpan(text: chunk, style: stack.last));
        }
      }
      lastIndex = match.end;

      final full = match.group(0) ?? '';
      if (full.toLowerCase().startsWith('<br')) {
        children.add(TextSpan(text: '\n', style: stack.last));
        continue;
      }

      final isClosing = match.group(1) == '/';
      final tag = (match.group(2) ?? '').toLowerCase();
      final attrs = match.group(3) ?? '';

      if (isClosing) {
        if (stack.length > 1) stack.removeLast();
        continue;
      }

      var nextStyle = stack.last;
      switch (tag) {
        case 'b':
        case 'strong':
          nextStyle = nextStyle.copyWith(fontWeight: FontWeight.w700);
        case 'i':
        case 'em':
          nextStyle = nextStyle.copyWith(fontStyle: FontStyle.italic);
        case 'u':
          nextStyle = nextStyle.copyWith(decoration: TextDecoration.underline);
        case 's':
        case 'del':
        case 'strike':
          nextStyle = nextStyle.copyWith(
            decoration: TextDecoration.lineThrough,
          );
        case 'code':
          nextStyle = nextStyle.copyWith(
            fontFamily: 'monospace',
            backgroundColor: linkColor.withValues(alpha: 0.08),
          );
        case 'a':
          nextStyle = nextStyle.copyWith(
            color: linkColor,
            decoration: TextDecoration.underline,
            fontWeight: FontWeight.w700,
          );
        case 'span':
        case 'font':
          nextStyle = _applyInlineStyle(nextStyle, attrs);
      }
      stack.add(nextStyle);
    }

    if (lastIndex < normalized.length) {
      final tail = _stripUnknownTags(normalized.substring(lastIndex));
      if (tail.isNotEmpty) {
        children.add(TextSpan(text: tail, style: stack.last));
      }
    }

    return TextSpan(style: baseStyle, children: children);
  }

  static String _stripUnknownTags(String text) {
    return text.replaceAll(RegExp(r'<[^>]*>'), '');
  }

  static TextStyle _applyInlineStyle(TextStyle current, String attrs) {
    var updated = current;
    final lower = attrs.toLowerCase();

    if (lower.contains('font-weight:bold') ||
        lower.contains('font-weight: bold') ||
        lower.contains('font-weight:700') ||
        lower.contains('font-weight: 700')) {
      updated = updated.copyWith(fontWeight: FontWeight.w700);
    }
    if (lower.contains('font-style:italic') ||
        lower.contains('font-style: italic')) {
      updated = updated.copyWith(fontStyle: FontStyle.italic);
    }
    if (lower.contains('text-decoration:underline') ||
        lower.contains('text-decoration: underline')) {
      updated = updated.copyWith(decoration: TextDecoration.underline);
    }
    if (lower.contains('text-decoration:line-through') ||
        lower.contains('text-decoration: line-through')) {
      updated = updated.copyWith(decoration: TextDecoration.lineThrough);
    }

    final colorMatch = RegExp(
      r'(?:^|[;\s"])color\s*:\s*(#[0-9a-fA-F]{3,8}|rgb\([^)]+\)|[a-zA-Z]+)',
      caseSensitive: false,
    ).firstMatch(attrs);
    if (colorMatch != null) {
      final parsed = _parseCssColor(colorMatch.group(1) ?? '');
      if (parsed != null) updated = updated.copyWith(color: parsed);
    }

    final bgMatch = RegExp(
      r'background(?:-color)?\s*:\s*(#[0-9a-fA-F]{3,8}|rgb\([^)]+\)|[a-zA-Z]+)',
      caseSensitive: false,
    ).firstMatch(attrs);
    if (bgMatch != null) {
      final parsed = _parseCssColor(bgMatch.group(1) ?? '');
      if (parsed != null) updated = updated.copyWith(backgroundColor: parsed);
    }

    return updated;
  }

  static Color? _parseCssColor(String raw) {
    final v = raw.trim().toLowerCase();
    if (v.startsWith('#')) {
      var hex = v.substring(1);
      if (hex.length == 3) {
        hex = hex.split('').map((c) => '$c$c').join();
      }
      if (hex.length == 6) {
        final parsed = int.tryParse('FF$hex', radix: 16);
        return parsed != null ? Color(parsed) : null;
      }
      if (hex.length == 8) {
        final parsed = int.tryParse(hex, radix: 16);
        return parsed != null ? Color(parsed) : null;
      }
    } else if (v.startsWith('rgb(') && v.endsWith(')')) {
      final parts = v
          .substring(4, v.length - 1)
          .split(',')
          .map((e) => int.tryParse(e.trim()))
          .toList();
      if (parts.length == 3 && parts.every((p) => p != null)) {
        return Color.fromARGB(255, parts[0]!, parts[1]!, parts[2]!);
      }
    }
    return switch (v) {
      'red' => Colors.red,
      'blue' => Colors.blue,
      'green' => Colors.green,
      'black' => Colors.black,
      'white' => Colors.white,
      'grey' || 'gray' => Colors.grey,
      'orange' => Colors.orange,
      'purple' => Colors.purple,
      'gold' => BrandColors.gold,
      _ => null,
    };
  }
}
