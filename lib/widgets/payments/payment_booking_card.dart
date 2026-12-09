import 'package:flutter/material.dart';

const paymentBg = Color(0xFFFEECE2);
const paymentPeach = Color(0xFFFFBE98);
const paymentSoft = Color(0xFFF7DED0);
const paymentRose = Color(0xFFE2BFB3);
const paymentInk = Color(0xFF473B37);

class MockPaymentBooking {
  final String id, service, vendor, status;
  final int totalHalalas, paidHalalas, depositPercent;
  final bool depositEnabled;
  MockPaymentBooking({required this.id, required this.service, required this.vendor,
    required this.status, required this.totalHalalas, required this.paidHalalas,
    required this.depositPercent, required this.depositEnabled});
  int get remaining => totalHalalas-paidHalalas;
}
final mockBookings = <MockPaymentBooking>[
  MockPaymentBooking(id:'BK-001',service:'قاعة الأفراح',vendor:'مؤسسة المناسبات',status:'awaiting_payment',totalHalalas:500000,paidHalalas:0,depositPercent:30,depositEnabled:true),
  MockPaymentBooking(id:'BK-002',service:'تصوير المناسبة',vendor:'استوديو الإبداع',status:'partially_paid',totalHalalas:150000,paidHalalas:50000,depositPercent:30,depositEnabled:true),
  MockPaymentBooking(id:'BK-003',service:'تنسيق وزينة',vendor:'لمسات',status:'awaiting_payment',totalHalalas:200000,paidHalalas:100000,depositPercent:50,depositEnabled:true),
  MockPaymentBooking(id:'BK-004',service:'ضيافة',vendor:'ضيافة الخير',status:'awaiting_payment',totalHalalas:80000,paidHalalas:0,depositPercent:0,depositEnabled:false),
];
String sar(int halalas) => '${(halalas/100).toStringAsFixed(2)} ر.س';
String paymentTypeLabel(String type) => {'deposit':'العربون','full':'كامل المبلغ','remaining':'المتبقي'}[type] ?? type;

class PaymentBookingCard extends StatelessWidget {
  final MockPaymentBooking booking;
  final bool selected;
  final VoidCallback? onTap;
  final String? paymentType;
  const PaymentBookingCard({super.key,required this.booking,this.selected=false,this.onTap,this.paymentType});
  @override Widget build(BuildContext context){
    return Card(color:Colors.white,elevation:1,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16)),
      child: InkWell(borderRadius:BorderRadius.circular(16),onTap:onTap,child:Padding(padding:const EdgeInsets.all(14),
        child:Row(children:[
          if(onTap!=null) Checkbox(value:selected,activeColor:paymentInk,onChanged:(_)=>onTap!()),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(booking.service,style:const TextStyle(fontWeight:FontWeight.bold,color:paymentInk)),
            const SizedBox(height:4),Text(booking.vendor,style:TextStyle(color:Colors.grey.shade600)),
            const SizedBox(height:8),Text('الإجمالي: ${sar(booking.totalHalalas)}'),
            Text('المدفوع: ${sar(booking.paidHalalas)}'),
            Text('المتبقي: ${sar(booking.remaining)}',style:const TextStyle(fontWeight:FontWeight.w600)),
            if(paymentType!=null)Padding(padding:const EdgeInsets.only(top:6),child:Text(paymentTypeLabel(paymentType!),style:const TextStyle(color:paymentInk,fontWeight:FontWeight.bold)))
          ])),
        ]))));
  }
}
