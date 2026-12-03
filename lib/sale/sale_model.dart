class PolishSaleModel {
  int? polishSaleMstID;
  String? polishDate;
  String? invoiceNo;
  int? invNo;
  String? invoiceDate;
  int? dueDay;
  String? dueDate;
  String? invCode;
  String? saleType;
  String? insuranceName;
  dynamic sGstPer;
  dynamic cGstPer;
  dynamic iGstPer;
  dynamic sGstAmont;
  dynamic cGstAmont;
  dynamic iGstAmont;
  dynamic sGstUsdAmont;
  dynamic cGstUsdAmont;
  dynamic iGstUsdAmont;
  dynamic totRsAmt;
  dynamic totUsdAmt;
  dynamic roundRs;
  dynamic roundUsd;
  dynamic netUsdAmount;
  dynamic netRsAmount;
  String? rdType;
  dynamic dollarRate;
  String? paymentRec;
  dynamic broPer;
  dynamic broRsAmount;
  dynamic broUSDAmount;
  int? brokerCode;
  int? bankCode;
  int? partyCode;
  dynamic finalRsAmount;
  dynamic finalUsdAmount;
  int? tPcs;
  dynamic tWeight;
  dynamic tRate;
  dynamic tAmount;
  dynamic tDRate;
  dynamic tDAmount;
  String? sflag;
  String? sDate;
  int? logID;
  String? pCID;
  int? ever;
  int? companyCode;
  // Footer LESS1 / LESS2 / ADD / Total / Remark (old Polish Sale Loose screen)
  String? chkLess1;
  dynamic less1Per;
  dynamic less1Rs;
  dynamic less1Usd;
  String? chkLess2;
  dynamic less2Per;
  dynamic less2Rs;
  dynamic less2Usd;
  String? chkAdd;
  dynamic addPer;
  dynamic addRs;
  dynamic addUsd;
  dynamic saleTotRs;
  dynamic saleTotUsd;
  String? remark;

  PolishSaleModel(
      {this.polishSaleMstID,
        this.polishDate,
        this.invoiceNo,
        this.invNo,
        this.invoiceDate,
        this.dueDay,
        this.dueDate,
        this.invCode,
        this.saleType,
        this.insuranceName,
        this.sGstPer,
        this.cGstPer,
        this.iGstPer,
        this.sGstAmont,
        this.cGstAmont,
        this.iGstAmont,
        this.sGstUsdAmont,
        this.cGstUsdAmont,
        this.iGstUsdAmont,
        this.totRsAmt,
        this.totUsdAmt,
        this.roundRs,
        this.roundUsd,
        this.netUsdAmount,
        this.netRsAmount,
        this.rdType,
        this.dollarRate,
        this.paymentRec,
        this.broPer,
        this.broRsAmount,
        this.broUSDAmount,
        this.brokerCode,
        this.bankCode,
        this.partyCode,
        this.finalRsAmount,
        this.finalUsdAmount,
        this.tPcs,
        this.tWeight,
        this.tRate,
        this.tAmount,
        this.tDRate,
        this.tDAmount,
        this.sflag,
        this.sDate,
        this.logID,
        this.pCID,
        this.ever,
        this.companyCode,
        this.chkLess1,
        this.less1Per,
        this.less1Rs,
        this.less1Usd,
        this.chkLess2,
        this.less2Per,
        this.less2Rs,
        this.less2Usd,
        this.chkAdd,
        this.addPer,
        this.addRs,
        this.addUsd,
        this.saleTotRs,
        this.saleTotUsd,
        this.remark});

  PolishSaleModel.fromJson(Map<String, dynamic> json) {
    polishSaleMstID = json['PolishSaleMstID'];
    polishDate = json['PolishDate'];
    invoiceNo = json['InvoiceNo'];
    invNo = json['InvNo'];
    invoiceDate = json['InvoiceDate'];
    dueDay = json['DueDay'];
    dueDate = json['DueDate'];
    invCode = json['InvCode'];
    saleType = json['SaleType'];
    insuranceName = json['InsuranceName'];
    sGstPer = json['SGstPer'];
    cGstPer = json['CGstPer'];
    iGstPer = json['IGstPer'];
    sGstAmont = json['SGstAmont'];
    cGstAmont = json['CGstAmont'];
    iGstAmont = json['IGstAmont'];
    sGstUsdAmont = json['SGstUsdAmont'];
    cGstUsdAmont = json['CGstUsdAmont'];
    iGstUsdAmont = json['IGstUsdAmont'];
    totRsAmt = json['TotRsAmt'];
    totUsdAmt = json['TotUsdAmt'];
    roundRs = json['RoundRs'];
    roundUsd = json['RoundUsd'];
    netUsdAmount = json['NetUsdAmount'];
    netRsAmount = json['NetRsAmount'];
    rdType = json['RdType'];
    dollarRate = json['DollarRate'];
    paymentRec = json['PaymentRec'];
    broPer = json['BroPer'];
    broRsAmount = json['BroRsAmount'];
    broUSDAmount = json['BroUSDAmount'];
    brokerCode = json['BrokerCode'];
    bankCode = json['BankCode'];
    partyCode = json['PartyCode'];
    finalRsAmount = json['FinalRsAmount'];
    finalUsdAmount = json['FinalUsdAmount'];
    tPcs = json['TPcs'];
    tWeight = json['TWeight'];
    tRate = json['TRate'];
    tAmount = json['TAmount'];
    tDRate = json['TDRate'];
    tDAmount = json['TDAmount'];
    sflag = json['Sflag'];
    sDate = json['SDate'];
    logID = json['LogID'];
    pCID = json['PCID'];
    ever = json['Ever'];
    companyCode = json['CompanyCode'];
    chkLess1 = json['ChkLess1']?.toString();
    less1Per = json['Less1Per'];
    less1Rs = json['Less1Rs'];
    less1Usd = json['Less1Usd'];
    chkLess2 = json['ChkLess2']?.toString();
    less2Per = json['Less2Per'];
    less2Rs = json['Less2Rs'];
    less2Usd = json['Less2Usd'];
    chkAdd = json['ChkAdd']?.toString();
    addPer = json['AddPer'];
    addRs = json['AddRs'];
    addUsd = json['AddUsd'];
    saleTotRs = json['SaleTotRs'];
    saleTotUsd = json['SaleTotUsd'];
    remark = json['Remark']?.toString();
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['PolishSaleMstID'] = polishSaleMstID;
    data['PolishDate'] = polishDate;
    data['InvoiceNo'] = invoiceNo;
    data['InvNo'] = invNo;
    data['InvoiceDate'] = invoiceDate;
    data['DueDay'] = dueDay;
    data['DueDate'] = dueDate;
    data['InvCode'] = invCode;
    data['SaleType'] = saleType;
    data['InsuranceName'] = insuranceName;
    data['SGstPer'] = sGstPer;
    data['CGstPer'] = cGstPer;
    data['IGstPer'] = iGstPer;
    data['SGstAmont'] = sGstAmont;
    data['CGstAmont'] = cGstAmont;
    data['IGstAmont'] = iGstAmont;
    data['SGstUsdAmont'] = sGstUsdAmont;
    data['CGstUsdAmont'] = cGstUsdAmont;
    data['IGstUsdAmont'] = iGstUsdAmont;
    data['TotRsAmt'] = totRsAmt;
    data['TotUsdAmt'] = totUsdAmt;
    data['RoundRs'] = roundRs;
    data['RoundUsd'] = roundUsd;
    data['NetUsdAmount'] = netUsdAmount;
    data['NetRsAmount'] = netRsAmount;
    data['RdType'] = rdType;
    data['DollarRate'] = dollarRate;
    data['PaymentRec'] = paymentRec;
    data['BroPer'] = broPer;
    data['BroRsAmount'] = broRsAmount;
    data['BroUSDAmount'] = broUSDAmount;
    data['BrokerCode'] = brokerCode;
    data['BankCode'] = bankCode;
    data['PartyCode'] = partyCode;
    data['FinalRsAmount'] = finalRsAmount;
    data['FinalUsdAmount'] = finalUsdAmount;
    data['TPcs'] = tPcs;
    data['TWeight'] = tWeight;
    data['TRate'] = tRate;
    data['TAmount'] = tAmount;
    data['TDRate'] = tDRate;
    data['TDAmount'] = tDAmount;
    data['Sflag'] = sflag;
    data['SDate'] = sDate;
    data['LogID'] = logID;
    data['PCID'] = pCID;
    data['Ever'] = ever;
    data['CompanyCode'] = companyCode;
    data['ChkLess1'] = chkLess1;
    data['Less1Per'] = less1Per;
    data['Less1Rs'] = less1Rs;
    data['Less1Usd'] = less1Usd;
    data['ChkLess2'] = chkLess2;
    data['Less2Per'] = less2Per;
    data['Less2Rs'] = less2Rs;
    data['Less2Usd'] = less2Usd;
    data['ChkAdd'] = chkAdd;
    data['AddPer'] = addPer;
    data['AddRs'] = addRs;
    data['AddUsd'] = addUsd;
    data['SaleTotRs'] = saleTotRs;
    data['SaleTotUsd'] = saleTotUsd;
    data['Remark'] = remark;
    return data;
  }
}
