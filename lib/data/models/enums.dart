
enum Section { hawala, khoraka }

enum TxType { receive, give }


enum Currency {
  afn(1),
  irt(1),
  usd(100),
  kaldar(1),
  eur(100);

  const Currency(this.factor);


  final int factor;
}