import 'package:dermis/elements.dart';
import 'dart:ui' as ui;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:dermis/main.dart';
import 'package:dermis/care.dart';
void main(){
 testWidgets('render Persian studio',(tester)async{
 tester.view.devicePixelRatio=1;
 tester.view.physicalSize=const Size(390,844);
 addTearDown(tester.view.reset);
 final key=GlobalKey();
 for(final e in {'Alexandria':'fonts/Alexandria.ttf','Vazirmatn':'fonts/Vazirmatn.ttf','packages/cupertino_icons/CupertinoIcons':'packages/cupertino_icons/assets/CupertinoIcons.ttf','MaterialIcons':'fonts/MaterialIcons-Regular.otf'}.entries){
 final loader=FontLoader(e.key)..addFont(rootBundle.load(e.value));
 await loader.load();
 }
 Care.shared.name='مهسا';
 await tester.pumpWidget(RepaintBoundary(key:key,child:MaterialApp(debugShowCheckedModeBanner:false,theme:studioTheme(),locale:const Locale('fa'),supportedLocales:const [Locale('fa')],localizationsDelegates:GlobalMaterialLocalizations.delegates,builder:(_,child)=>CanvasPage(child!),home:const PhotoPage())));
 await tester.runAsync(()async{await precacheImage(const AssetImage('art/portrait.png'),tester.element(find.byType(PhotoPage)));});
 await tester.pumpAndSettle();
 Future<void> capture(String name)async{
 final boundary=key.currentContext!.findRenderObject() as RenderRepaintBoundary;
 await tester.runAsync(()async{
 final image=await boundary.toImage();
 final data=await image.toByteData(format:ui.ImageByteFormat.png);
 File('$name.png').writeAsBytesSync(data!.buffer.asUint8List());
 image.dispose();
 });
 }
 await capture('home');
 await tester.tap(find.byTooltip('تقویم'));
 await tester.pumpAndSettle();
 await capture('routine');
 tester.view.physicalSize=const Size(320,680);
 tester.platformDispatcher.textScaleFactorTestValue=1.35;
 addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
 await tester.pumpAndSettle();
 await tester.tap(find.byTooltip('خانه'));
 await tester.pumpAndSettle();
 await tester.tap(find.byTooltip('من'));
 await tester.pumpAndSettle();
 });
}
