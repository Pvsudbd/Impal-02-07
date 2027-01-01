// import 'dart:io';
// import 'dart:math' as math;

// import 'package:analyzer/dart/analysis/features.dart';
// import 'package:analyzer/dart/analysis/utilities.dart';
// import 'package:analyzer/dart/ast/ast.dart';
// import 'package:analyzer/dart/ast/visitor.dart';

// class _ClassMetrics {
//   final String name;
//   final String file;
//   final String? superName;
//   final int loc;
//   final int wmcMethods;
//   final int wmcWeighted;
//   final int dit;
//   final int cbo;
//   final double lcom;

//   _ClassMetrics({
//     required this.name,
//     required this.file,
//     required this.superName,
//     required this.loc,
//     required this.wmcMethods,
//     required this.wmcWeighted,
//     required this.dit,
//     required this.cbo,
//     required this.lcom,
//   });
// }

// class _MethodBodyInspector extends RecursiveAstVisitor<void> {
//   final Set<String> classFields;
//   final Set<String> allDeclaredClasses;
//   final String selfClass;

//   int branches = 0;
//   final Set<String> accessedFields = <String>{};
//   final Set<String> referencedTypes = <String>{};

//   _MethodBodyInspector({
//     required this.classFields,
//     required this.allDeclaredClasses,
//     required this.selfClass,
//   });

//   @override
//   void visitIfStatement(IfStatement node) {
//     branches++;
//     super.visitIfStatement(node);
//   }

//   @override
//   void visitForStatement(ForStatement node) {
//     branches++;
//     super.visitForStatement(node);
//   }

//   @override
//   void visitWhileStatement(WhileStatement node) {
//     branches++;
//     super.visitWhileStatement(node);
//   }

//   @override
//   void visitDoStatement(DoStatement node) {
//     branches++;
//     super.visitDoStatement(node);
//   }

//   @override
//   void visitSwitchCase(SwitchCase node) {
//     branches++;
//     super.visitSwitchCase(node);
//   }

//   @override
//   void visitSwitchPatternCase(SwitchPatternCase node) {
//     branches++;
//     super.visitSwitchPatternCase(node);
//   }

//   @override
//   void visitCatchClause(CatchClause node) {
//     branches++;
//     super.visitCatchClause(node);
//   }

//   @override
//   void visitConditionalExpression(ConditionalExpression node) {
//     branches++;
//     super.visitConditionalExpression(node);
//   }

//   @override
//   void visitBinaryExpression(BinaryExpression node) {
//     final op = node.operator.lexeme;
//     if (op == '&&' || op == '||' || op == '??') {
//       branches++;
//     }
//     super.visitBinaryExpression(node);
//   }

//   @override
//   void visitSimpleIdentifier(SimpleIdentifier node) {
//     final id = node.name;
//     if (classFields.contains(id)) {
//       accessedFields.add(id);
//     }
//     if (id != selfClass && allDeclaredClasses.contains(id)) {
//       referencedTypes.add(id);
//     }
//     super.visitSimpleIdentifier(node);
//   }

//   @override
//   void visitNamedType(NamedType node) {
//     final t = node.name2.lexeme;
//     if (t != selfClass && allDeclaredClasses.contains(t)) {
//       referencedTypes.add(t);
//     }
//     super.visitNamedType(node);
//   }
// }

// class _RawClassInfo {
//   final String name;
//   final String file;
//   final String? superName;
//   final int loc;
//   final ClassDeclaration decl;
//   final Set<String> importedTypes;

//   _RawClassInfo({
//     required this.name,
//     required this.file,
//     required this.superName,
//     required this.loc,
//     required this.decl,
//     required this.importedTypes,
//   });
// }

// void main(List<String> args) {
//   final repoRoot = Directory.current.path;
//   final targets = args.isNotEmpty
//       ? args
//       : ['frontend/lib', 'backend/lib'];

//   final dartFiles = <File>[];
//   for (final rel in targets) {
//     final dir = Directory('$repoRoot/$rel');
//     if (!dir.existsSync()) continue;
//     for (final entity in dir.listSync(recursive: true)) {
//       if (entity is File &&
//           entity.path.endsWith('.dart') &&
//           !entity.path.endsWith('.g.dart') &&
//           !entity.path.endsWith('.freezed.dart')) {
//         dartFiles.add(entity);
//       }
//     }
//   }

//   final rawClasses = <_RawClassInfo>[];
//   final superMap = <String, String?>{};
//   final allClassNames = <String>{};

//   for (final file in dartFiles) {
//     final parsed = parseFile(
//       path: file.path,
//       featureSet: FeatureSet.latestLanguageVersion(),
//       throwIfDiagnostics: false,
//     );
//     final unit = parsed.unit;
//     final lineInfo = parsed.lineInfo;
//     final imports = unit.directives
//         .whereType<ImportDirective>()
//         .map((d) => d.uri.stringValue ?? '')
//         .where((u) => u.isNotEmpty)
//         .toSet();

//     for (final decl in unit.declarations.whereType<ClassDeclaration>()) {
//       final clsName = decl.name.lexeme;
//       final superName = decl.extendsClause?.superclass.name2.lexeme;
//       final startLine = lineInfo.getLocation(decl.offset).lineNumber;
//       final endLine = lineInfo.getLocation(decl.end).lineNumber;
//       final loc = math.max(1, endLine - startLine + 1);
//       final normRoot = repoRoot.replaceAll('\\', '/').toLowerCase();
//       final normFull = file.path.replaceAll('\\', '/');
//       final relPath = normFull.toLowerCase().startsWith('$normRoot/')
//           ? normFull.substring(normRoot.length + 1)
//           : normFull;

//       rawClasses.add(_RawClassInfo(
//         name: clsName,
//         file: relPath,
//         superName: superName,
//         loc: loc,
//         decl: decl,
//         importedTypes: imports,
//       ));
//       allClassNames.add(clsName);
//       superMap[clsName] = superName;
//     }
//   }

//   int computeDit(String clsName) {
//     int depth = 1; // In Dart every class implicitly extends Object (depth >= 1)
//     String? cur = superMap[clsName];
//     final seen = <String>{clsName};
//     while (cur != null && cur.isNotEmpty && cur != 'Object' && !seen.contains(cur)) {
//       seen.add(cur);
//       depth++;
//       cur = superMap[cur];
//     }
//     return depth;
//   }

//   final results = <_ClassMetrics>[];

//   for (final info in rawClasses) {
//     final fields = <String>{};
//     final methodFieldAccess = <Set<String>>[];
//     final coupledClasses = <String>{};
//     int wmcMethods = 0;
//     int wmcWeighted = 0;

//     if (info.superName != null &&
//         info.superName != info.name &&
//         allClassNames.contains(info.superName)) {
//       coupledClasses.add(info.superName!);
//     }

//     for (final member in info.decl.members) {
//       if (member is FieldDeclaration) {
//         for (final v in member.fields.variables) {
//           fields.add(v.name.lexeme);
//         }
//         final typeNode = member.fields.type;
//         if (typeNode is NamedType) {
//           final t = typeNode.name2.lexeme;
//           if (t != info.name && allClassNames.contains(t)) {
//             coupledClasses.add(t);
//           }
//         }
//       } else if (member is MethodDeclaration) {
//         wmcMethods++;
//         final inspector = _MethodBodyInspector(
//           classFields: fields,
//           allDeclaredClasses: allClassNames,
//           selfClass: info.name,
//         );
//         member.visitChildren(inspector);
//         wmcWeighted += (1 + inspector.branches);
//         methodFieldAccess.add(inspector.accessedFields);
//         coupledClasses.addAll(inspector.referencedTypes);
//       }
//     }

//     // LCOM1 (Chidamber & Kemerer): |P| - |Q| floored at 0, normalized to [0..1] by pairs,
//     // or classic LCOM = max(0, P - Q). Here we track LCOM-HS / normalized [0..1] = max(0, P-Q) / pairs.
//     double lcomNorm = 0.0;
//     final mCount = methodFieldAccess.length;
//     if (mCount >= 2 && fields.isNotEmpty) {
//       int p = 0;
//       int q = 0;
//       for (int i = 0; i < mCount; i++) {
//         for (int j = i + 1; j < mCount; j++) {
//           if (methodFieldAccess[i].intersection(methodFieldAccess[j]).isEmpty) {
//             p++;
//           } else {
//             q++;
//           }
//         }
//       }
//       final pairs = mCount * (mCount - 1) / 2.0;
//       lcomNorm = pairs > 0 ? math.max(0, p - q) / pairs : 0.0;
//     }

//     results.add(_ClassMetrics(
//       name: info.name,
//       file: info.file,
//       superName: info.superName,
//       loc: info.loc,
//       wmcMethods: wmcMethods,
//       wmcWeighted: wmcWeighted,
//       dit: computeDit(info.name),
//       cbo: coupledClasses.length,
//       lcom: lcomNorm,
//     ));
//   }

//   void printSummary(String label, List<_ClassMetrics> list, int fileCount) {
//     final n = list.length;
//     final avgWmc = list.fold<int>(0, (s, c) => s + c.wmcWeighted) / n;
//     final maxWmc = list.reduce((a, b) => a.wmcWeighted >= b.wmcWeighted ? a : b);
//     final avgMethods = list.fold<int>(0, (s, c) => s + c.wmcMethods) / n;
//     final avgDit = list.fold<int>(0, (s, c) => s + c.dit) / n;
//     final maxDit = list.reduce((a, b) => a.dit >= b.dit ? a : b);
//     final avgCbo = list.fold<int>(0, (s, c) => s + c.cbo) / n;
//     final maxCbo = list.reduce((a, b) => a.cbo >= b.cbo ? a : b);
//     final avgLcom = list.fold<double>(0, (s, c) => s + c.lcom) / n;

//     print('=== $label ===');
//     print('Files: $fileCount | Classes: $n');
//     print('WMC (weighted CC): avg=${avgWmc.toStringAsFixed(2)}, max=${maxWmc.wmcWeighted} (${maxWmc.name} in ${maxWmc.file}) | avgMethods=${avgMethods.toStringAsFixed(2)}');
//     print('DIT: avg=${avgDit.toStringAsFixed(2)}, max=${maxDit.dit} (${maxDit.name} -> ${maxDit.superName})');
//     print('CBO (in-repo class refs): avg=${avgCbo.toStringAsFixed(2)}, max=${maxCbo.cbo} (${maxCbo.name} in ${maxCbo.file})');
//     print('LCOM (normalized [0..1]): avg=${avgLcom.toStringAsFixed(3)}');
//   }

//   final feFiles = dartFiles.where((f) => f.path.replaceAll('\\', '/').contains('/frontend/')).length;
//   final beFiles = dartFiles.where((f) => f.path.replaceAll('\\', '/').contains('/backend/')).length;
//   final feCls = results.where((c) => c.file.startsWith('frontend/')).toList();
//   final beCls = results.where((c) => c.file.startsWith('backend/')).toList();

//   printSummary('TOTAL (Frontend + Backend)', results, dartFiles.length);
//   if (feCls.isNotEmpty) printSummary('FRONTEND (frontend/lib)', feCls, feFiles);
//   if (beCls.isNotEmpty) printSummary('BACKEND (backend/lib)', beCls, beFiles);

//   final sortedByWmc = [...results]..sort((a, b) => b.wmcWeighted.compareTo(a.wmcWeighted));
//   print('--- TOP 5 WMC CLASSES ---');
//   for (final c in sortedByWmc.take(5)) {
//     print('${c.name} (${c.file}): WMC=${c.wmcWeighted}, methods=${c.wmcMethods}, DIT=${c.dit}, CBO=${c.cbo}, LCOM=${c.lcom.toStringAsFixed(2)}, LOC=${c.loc}');
//   }
// }
