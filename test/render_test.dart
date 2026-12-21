import 'package:dermis/elements.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  testWidgets('static art reuses its raster until size, density or product changes',(tester) async {
    Future<RawImage> paint(double width,double dpr,String kind)async{
      await tester.pumpWidget(MediaQuery(data:MediaQueryData(devicePixelRatio:dpr),child:Center(child:SizedBox(width:width,child:Bottle(kind)))));
      return tester.widget<RawImage>(find.byType(RawImage));
    }
    final first=(await paint(48,2,'cream')).image!;
    expect(first.width,96);
    expect((await paint(48,2,'cream')).image,same(first));
    expect((await paint(48,2,'spf')).image,isNot(same(first)));
    expect((await paint(40,2,'spf')).image!.width,80);
    expect((await paint(40,3,'spf')).image!.width,120);
  });
}
