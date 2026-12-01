import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

final money = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
final db = FirebaseFirestore.instance;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const KasirApp());
}

class KasirApp extends StatelessWidget {
  const KasirApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Kasir Sembako',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
    home: const Gate(),
  );
}

class Gate extends StatelessWidget {
  const Gate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: FirebaseAuth.instance.authStateChanges(),
    builder: (context, snap) {
      if (snap.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return snap.data == null ? const LoginPage() : const HomePage();
    },
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(), pass = TextEditingController();
  bool busy = false;
  String? error;
  Future<void> submit(bool register) async {
    setState(() { busy = true; error = null; });
    try {
      if (register) {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email.text.trim(), password: pass.text);
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(email: email.text.trim(), password: pass.text);
      }
    } on FirebaseAuthException catch (e) {
      setState(() => error = e.message ?? e.code);
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Padding(
      padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.storefront, size: 64, color: Colors.green),
        const Text('KASIR TOKO SEMBAKO', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 20),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Kata sandi (min. 6 karakter)', border: OutlineInputBorder())),
        if (error != null) Padding(padding: const EdgeInsets.all(8), child: Text(error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 12),
        if (busy) const CircularProgressIndicator() else Row(children: [
          Expanded(child: FilledButton(onPressed: () => submit(false), child: const Text('Masuk'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: () => submit(true), child: const Text('Daftar'))),
        ]),
        const SizedBox(height: 8),
        const Text('Buat akun toko pertama kali melalui tombol Daftar.', textAlign: TextAlign.center),
      ]),
    ))),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  int tab = 0;
  final pages = const [DashboardPage(), ProductsPage(), CashierPage(), ReportsPage(), ExpensesPage()];
  final labels = const ['Ringkasan', 'Barang', 'Kasir', 'Laporan', 'Biaya'];
  final icons = const [Icons.dashboard, Icons.inventory_2, Icons.point_of_sale, Icons.bar_chart, Icons.payments];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Kasir Sembako • ${labels[tab]}'), actions: [
      IconButton(tooltip: 'Keluar', onPressed: () => FirebaseAuth.instance.signOut(), icon: const Icon(Icons.logout))
    ]),
    body: pages[tab],
    bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (v) => setState(() => tab = v),
      destinations: List.generate(5, (i) => NavigationDestination(icon: Icon(icons[i]), label: labels[i]))),
  );
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
    stream: db.collection('sales').snapshots(),
    builder: (context, snap) {
      final docs = snap.data?.docs ?? [];
      final today = DateTime.now();
      final todays = docs.where((d) {
        final dt = (d.data()['createdAt'] as Timestamp?)?.toDate();
        return dt != null && dt.year == today.year && dt.month == today.month && dt.day == today.day;
      }).toList();
      final total = todays.fold<num>(0, (s,d) => s + (d.data()['total'] as num? ?? 0));
      return ListView(padding: const EdgeInsets.all(16), children: [
        _metric('Penjualan hari ini', money.format(total), Icons.trending_up),
        _metric('Jumlah transaksi hari ini', '${todays.length}', Icons.receipt_long),
        _metric('Jumlah jenis barang', 'Data tersimpan di cloud', Icons.inventory),
        const SizedBox(height: 12),
        const Text('Transaksi terbaru', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        ...docs.take(8).map((d) => ListTile(leading: const Icon(Icons.receipt), title: Text(d.id),
          subtitle: Text((d.data()['payment'] ?? 'Tunai').toString()), trailing: Text(money.format(d.data()['total'] ?? 0)))),
      ]);
    },
  );
}
Widget _metric(String title, String value, IconData icon) => Card(child: ListTile(
  leading: CircleAvatar(backgroundColor: Colors.green.shade100, child: Icon(icon, color: Colors.green.shade900)),
  title: Text(title), subtitle: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
));

class ProductsPage extends StatelessWidget {
  const ProductsPage({super.key});
  Future<void> edit(BuildContext context, [String? id, Map<String,dynamic>? old]) async {
    final name = TextEditingController(text: old?['name'] ?? '');
    final sku = TextEditingController(text: old?['sku'] ?? '');
    final buy = TextEditingController(text: '${old?['buyPrice'] ?? ''}');
    final sell = TextEditingController(text: '${old?['sellPrice'] ?? ''}');
    final stock = TextEditingController(text: '${old?['stock'] ?? ''}');
    final unit = TextEditingController(text: old?['unit'] ?? 'pcs');
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(id == null ? 'Tambah barang' : 'Edit barang'),
      content: SingleChildScrollView(child: Column(children: [
        _field(name,'Nama barang'), _field(sku,'Kode / barcode'), _field(buy,'Harga modal', numeric:true),
        _field(sell,'Harga jual', numeric:true), _field(stock,'Stok awal', numeric:true), _field(unit,'Satuan (pcs/kg/liter)'),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('Simpan'))],
    ));
    if (ok == true && name.text.trim().isNotEmpty) {
      final data = {'name':name.text.trim(),'sku':sku.text.trim(),'buyPrice':num.tryParse(buy.text) ?? 0,
        'sellPrice':num.tryParse(sell.text) ?? 0,'stock':num.tryParse(stock.text) ?? 0,'unit':unit.text.trim(),
        'updatedAt':FieldValue.serverTimestamp()};
      if (id == null) { data['createdAt'] = FieldValue.serverTimestamp(); await db.collection('products').add(data); }
      else { await db.collection('products').doc(id).update(data); }
    }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: FloatingActionButton.extended(onPressed: () => edit(context), icon: const Icon(Icons.add), label: const Text('Tambah barang')),
    body: StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
      stream: db.collection('products').orderBy('name').snapshots(),
      builder: (context,snap) {
        if (!snap.hasData) return const Center(child:CircularProgressIndicator());
        if (snap.data!.docs.isEmpty) return const Center(child:Text('Belum ada barang. Tekan Tambah barang.'));
        return ListView(children: snap.data!.docs.map((d) {
          final p=d.data(); final low=(p['stock'] as num? ?? 0)<=5;
          return ListTile(leading: const Icon(Icons.inventory_2), title: Text(p['name'] ?? ''),
            subtitle: Text('Stok: ${p['stock']} ${p['unit'] ?? ''} • Modal ${money.format(p['buyPrice'] ?? 0)}'),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money.format(p['sellPrice'] ?? 0), style: const TextStyle(fontWeight:FontWeight.bold)),
              if (low) const Text('Stok menipis', style: TextStyle(color:Colors.red,fontSize:11))
            ]),
            onTap: () => edit(context,d.id,p),
            onLongPress: () async { if (await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Hapus barang?'),actions:[
              TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Batal')),
              TextButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Hapus'))]))==true) await db.collection('products').doc(d.id).delete(); },
          );
        }).toList());
      },
    ),
  );
}
Widget _field(TextEditingController c, String label, {bool numeric=false}) => Padding(
  padding: const EdgeInsets.only(bottom:10), child: TextField(controller:c, keyboardType:numeric?TextInputType.number:TextInputType.text,
  decoration:InputDecoration(labelText:label,border:const OutlineInputBorder())),
);

class CashierPage extends StatefulWidget {
  const CashierPage({super.key});
  @override
  State<CashierPage> createState() => _CashierPageState();
}
class _CashierPageState extends State<CashierPage> {
  final Map<String,Map<String,dynamic>> cart = {};
  String payment = 'Tunai';
  num get total => cart.values.fold<num>(0,(s,p)=>s+(p['sellPrice'] as num)*(p['qty'] as num));
  Future<void> addProduct(QueryDocumentSnapshot<Map<String,dynamic>> d) async {
    final p=d.data(); final current=cart[d.id]?['qty'] as num? ?? 0;
    if (current+1 > (p['stock'] as num? ?? 0)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Stok tidak mencukupi'))); return;
    }
    setState(()=>cart[d.id]={'name':p['name'],'sellPrice':p['sellPrice'] ?? 0,'buyPrice':p['buyPrice'] ?? 0,'qty':current+1,'unit':p['unit'] ?? 'pcs'});
  }
  Future<void> checkout() async {
    if (cart.isEmpty) return;
    final paid=TextEditingController(text: total.toStringAsFixed(0));
    final amount=await showDialog<num>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Pembayaran'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        Text('Total: ${money.format(total)}'),
        DropdownButtonFormField<String>(value:payment,items:['Tunai','Transfer','QRIS','Debit'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v){if(v!=null)setState(()=>payment=v);}),
        const SizedBox(height:8),TextField(controller:paid,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Uang diterima',border:OutlineInputBorder())),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Batal')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,num.tryParse(paid.text)),child:const Text('Simpan transaksi'))]));
    if (amount==null) return;
    if (payment=='Tunai' && amount<total) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Uang diterima kurang'))); return; }
    try {
      final saleRef=db.collection('sales').doc();
      await db.runTransaction((tx) async {
        final refs=<String,DocumentReference<Map<String,dynamic>>>{for(final id in cart.keys) id:db.collection('products').doc(id)};
        final snaps=<String,DocumentSnapshot<Map<String,dynamic>>>{};
        for(final id in refs.keys){snaps[id]=await tx.get(refs[id]!);}
        for(final id in refs.keys){
          final stock=snaps[id]!.data()?['stock'] as num? ?? 0;
          final qty=cart[id]!['qty'] as num;
          if(stock<qty) throw Exception('Stok barang berubah/tidak cukup. Muat ulang kasir.');
          tx.update(refs[id]!,{'stock':stock-qty,'updatedAt':FieldValue.serverTimestamp()});
        }
        tx.set(saleRef,{'items':cart.entries.map((e)=>{'productId':e.key,...e.value}).toList(),
          'total':total,'paid':amount,'change':amount-total,'payment':payment,'createdAt':FieldValue.serverTimestamp(),
          'cashier':FirebaseAuth.instance.currentUser?.uid});
      });
      if(mounted){setState(()=>cart.clear());ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Transaksi tersimpan. Kembalian ${money.format(amount-total)}')));}
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Gagal: $e'))); }
  }
  @override
  Widget build(BuildContext context) => Column(children:[
    Padding(padding:const EdgeInsets.all(12),child:TextField(decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Cari barang dari daftar di bawah',border:OutlineInputBorder()),onChanged:(v)=>setState((){}))),
    Expanded(child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:db.collection('products').orderBy('name').snapshots(),builder:(context,snap){
      if(!snap.hasData)return const Center(child:CircularProgressIndicator());
      return ListView(children:snap.data!.docs.map((d){final p=d.data();return ListTile(title:Text(p['name']??''),subtitle:Text('${money.format(p['sellPrice']??0)} • stok ${p['stock']}'),trailing:IconButton(icon:const Icon(Icons.add_circle,color:Colors.green),onPressed:()=>addProduct(d)));}).toList());
    })),
    const Divider(height:1),
    Container(color:Theme.of(context).colorScheme.surfaceContainer, padding:const EdgeInsets.all(12),child:Column(children:[
      ...cart.entries.map((e)=>Row(children:[Expanded(child:Text('${e.value['name']} × ${e.value['qty']}')),Text(money.format((e.value['sellPrice'] as num)*(e.value['qty'] as num))),IconButton(onPressed:()=>setState(()=>cart.remove(e.key)),icon:const Icon(Icons.close,size:18))])),
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('TOTAL',style:TextStyle(fontWeight:FontWeight.bold)),Text(money.format(total),style:const TextStyle(fontWeight:FontWeight.bold,fontSize:20))]),
      const SizedBox(height:8),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:cart.isEmpty?null:checkout,icon:const Icon(Icons.payment),label:const Text('Bayar & simpan transaksi'))),
    ]))
  ]);
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
    stream:db.collection('sales').orderBy('createdAt',descending:true).snapshots(),
    builder:(context,snap){
      if(!snap.hasData)return const Center(child:CircularProgressIndicator());
      final docs=snap.data!.docs;
      final revenue=docs.fold<num>(0,(s,d)=>s+(d.data()['total'] as num? ?? 0));
      final profit=docs.fold<num>(0,(s,d){
        final items=(d.data()['items'] as List? ?? []);
        return s+items.fold<num>(0,(a,x)=>a+(((x['sellPrice'] as num? ?? 0)-(x['buyPrice'] as num? ?? 0))*(x['qty'] as num? ?? 0)));
      });
      return ListView(padding:const EdgeInsets.all(16),children:[
        _metric('Total omzet tersimpan',money.format(revenue),Icons.point_of_sale),
        _metric('Estimasi laba kotor',money.format(profit),Icons.account_balance_wallet),
        _metric('Total transaksi','${docs.length}',Icons.receipt),
        const SizedBox(height:12),const Text('Riwayat transaksi',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
        ...docs.map((d){final x=d.data();final dt=(x['createdAt'] as Timestamp?)?.toDate();return ListTile(leading:const Icon(Icons.receipt_long),title:Text(money.format(x['total']??0)),subtitle:Text('${dt==null?'Waktu belum tersedia':DateFormat('dd-MM-yyyy HH:mm').format(dt)} • ${x['payment']??''}'));})
      ]);
    },
  );
}

class ExpensesPage extends StatelessWidget {
  const ExpensesPage({super.key});
  Future<void> add(BuildContext context) async {
    final title=TextEditingController(), amount=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Catat pengeluaran'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[_field(title,'Keterangan'),_field(amount,'Nominal',numeric:true)]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Batal')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Simpan'))]));
    if(ok==true && title.text.trim().isNotEmpty && (num.tryParse(amount.text)??0)>0){
      await db.collection('expenses').add({'title':title.text.trim(),'amount':num.parse(amount.text),'createdAt':FieldValue.serverTimestamp()});
    }
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    floatingActionButton:FloatingActionButton.extended(onPressed:()=>add(context),icon:const Icon(Icons.add),label:const Text('Tambah biaya')),
    body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:db.collection('expenses').orderBy('createdAt',descending:true).snapshots(),builder:(context,snap){
      if(!snap.hasData)return const Center(child:CircularProgressIndicator());
      final total=snap.data!.docs.fold<num>(0,(s,d)=>s+(d.data()['amount'] as num? ?? 0));
      return ListView(padding:const EdgeInsets.all(16),children:[
        _metric('Total pengeluaran tercatat',money.format(total),Icons.money_off),
        ...snap.data!.docs.map((d)=>ListTile(leading:const Icon(Icons.receipt),title:Text(d.data()['title']??''),trailing:Text(money.format(d.data()['amount']??0))))
      ]);
    }),
  );
}
