import 'package:equatable/equatable.dart';
import '../../../../../core/models/model.dart';
import 'package:maleva/core/models/shared/sale_edit_detail_model.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/save_date_checks.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/vessel_pick.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/tr_quote_fill.dart';

const Object _sentinel = Object();

abstract class SalesOrderAddState extends Equatable {
  @override List<Object?> get props => [];
}

class SalesOrderAddInitial extends SalesOrderAddState {}
class SalesOrderAddLoading extends SalesOrderAddState {}
class SalesOrderAddError extends SalesOrderAddState {
  final String message;
  SalesOrderAddError(this.message);
  @override List<Object?> get props => [message];
}

class SalesOrderAddLoaded extends SalesOrderAddState {
  final bool progress;
  final bool showSearch;
  final List<String> poPendingRemarks;

  final List<SaleEditDetailModel> productViewList;
  final List<int> productIds;
  final int? productUpdateIndex;
  final int productId;

  final double totalAmount;
  final double taxAmount;
  final double currencyValue;
  final double actualAmount;
  final double coinage;

  final int custId;
  final int statusId;
  final int jobTypeId;
  final int lAgentCompanyId;
  final int lAgentId;
  final int oAgentCompanyId;
  final int oAgentId;
  final int sealEmpId1;
  final int sealEmpId2;
  final int sealEmpId3;
  final int breakEmpId1;
  final int breakEmpId2;
  final int breakEmpId3;
  final int boardOfficerId1;
  final int boardOfficerId2;
  final int originId;
  final int destinationId;
  final int editId;
  /// The order as Java read it (empty for a new one): the save starts from it, so fields this
  /// form does not show are sent back unchanged.
  final Map<String, dynamic> loadedMaster;
  /// `seaFreight` of the edit answer (the sea freight card reads it once).
  final Map<String, dynamic> loadedSeaFreight;
  /// The invoice that bills this job (Java `/invoice-link`); empty when not invoiced.
  final String invoiceNo;
  final int enquiryId;

  final String dtpSaleOrderdate;
  final String dtpOETAdate;
  final String dtpOETBdate;
  final String dtpOETDdate;
  final String dtpLETAdate;
  final String dtpLETBdate;
  final String dtpLETDdate;
  final String dtpFlightTimedate;
  final String dtpPickUpdate;
  final String dtpDeliverydate;
  final String dtpWHEntrydate;
  final String dtpWHExitdate;
  final String dtpFW1date;
  final String dtpFW2date;
  final String dtpFW3date;

  final bool checkBoxValueOETA;
  final bool checkBoxValueOETB;
  final bool checkBoxValueOETD;
  final bool checkBoxValueLETA;
  final bool checkBoxValueFlightTime;
  final bool checkBoxValueLETB;
  final bool checkBoxValueLETD;
  final bool checkBoxValuePickUp;
  final bool checkBoxValueDelivery;
  final bool checkBoxValueWHEntry;
  final bool checkBoxValueWHExit;
  final bool checkBoxValueFW1;
  final bool checkBoxValueFW2;
  final bool checkBoxValueFW3;

  final bool visibleOffVessel;
  final bool visibleLoadingVessel;
  final bool visibleLETA;
  final bool visibleFlightTime;
  final bool visibleLETB;
  final bool visibleLETD;
  final bool visibleAWBNo;
  final bool visibleBLCopy;
  final bool visibleFORWARDING;
  final bool visibleOrigin;
  final bool visibleDestination;
  final bool visibleZB;
  final bool visibleOETA;
  final bool visibleOETB;
  final bool visibleOETD;
  final bool visibleOShippingAgent;
  final bool visibleOAgentName;
  final bool visibleOScn;
  final bool visibleLScn;
  final bool visibleLShippingAgent;
  final bool visibleLAgentName;
  final bool visibleLVesselType;
  final bool visibleOVesselType;
  final bool visibleOPort;
  final bool visibleLPort;
  final bool visibleProductview;
  final bool visibleFW1;
  final bool visibleFW2;
  final bool visibleFW3;
  final bool visibleGC;

  final bool disabledBillType;
  final bool disabledAmount1;
  final bool disabledAmount2;

  final String dropdownValue;
  final String? dropdownValueTruckSize;
  final String? dropdownValueFW1;
  final String? dropdownValueFW2;
  final String? dropdownValueFW3;
  final String? dropdownValueZB1;
  final String? dropdownValueZB2;

  final List<dynamic> pickUpAddressList;
  final List<dynamic> pickUpQuantityList;
  final List<dynamic> pickUpWeightList; // PUDHUSA ADD PANNADHU
  final List<dynamic> deliveryAddressList;
  final List<dynamic> deliveryQuantityList;
  final List<dynamic> deliveryWeightList; // PUDHUSA ADD PANNADHU

  final String txtJobNo;
  final String txtCustomer;
  /// The customer's own customer (Daikin on a CIVA job): id 0 and '' for none.
  final int endCustomerId;

  /// Berth or Boat per side ('BERTH', 'BOAT' or ''), and whose boat ('MALEVA', 'AGENT') while it is BOAT.
  /// Java fields `loadBy`, `boatName`, `offLoadBy`, `offBoatName` (change sale-order-web-parity).
  final String loadBy;
  final String boatName;
  final String offLoadBy;
  final String offBoatName;

  /// Vessel Status per side ('PUMPING', 'ON ARRIVAL', 'BOAT SUPPLY' or ''). Java fields `loadVesselStatus`,
  /// `offVesselStatus` (change sale-order-vessel-status).
  final String loadVesselStatus;
  final String offVesselStatus;

  /// Clearance Date: the day the customer asks the clearance for, 'yyyy-MM-dd' or '' (Java `clearanceDate`,
  /// change sale-order-clearance-date). Shown for the job types that tick CLEARANCE DATE.
  final String clearanceDate;
  final bool visibleClearanceDate;

  /// A one-line note for the user after a boat pick ("Added: BOARDING CHARGES…"); '' when there is none.
  final String boatNotice;
  final String txtEndCustomer;
  final String txtJobType;
  final String txtJobStatus;
  final String txtRemarks;
  final String txtDoDescription;
  final String txtWeight;
  final String txtQuantity;
  final String txtTruckSize;
  final String txtAWBNo;
  final String txtBLCopy;
  final String txtPTWNo;
  final String txtCommodityType;
  final String txtCargo;
  final String txtLAgentCompany;
  final String txtLAgentName;
  final String txtLSCN;
  final String txtLoadingVessel;
  final String txtLPort;
  final String txtLVesselType;
  final String txtOAgentCompany;
  final String txtOAgentName;
  final String txtOSCN;
  final String txtOffVessel;
  final String txtOPort;
  final String txtOVesselType;
  final String txtPickUpAddress;
  final String txtPickUpQuantity;
  final String txtPickUpWeight; // PUDHUSA ADD PANNADHU
  final String txtDeliveryAddress;
  final String txtDeliveryQuantity;
  final String txtDeliveryWeight; // PUDHUSA ADD PANNADHU
  final String txtWarehouseAddress;
  final String txtOrigin;
  final String txtDestination;
  final String txtSmk1;
  final String txtSmk2;
  final String txtSmk3;
  final String txtENRef1;
  final String txtENRef2;
  final String txtENRef3;
  final String txtExRef1;
  final String txtExRef2;
  final String txtExRef3;
  final String txtSealByEmp1;
  final String txtSealByEmp2;
  final String txtSealByEmp3;
  final String txtBreakByEmp1;
  final String txtBreakByEmp2;
  final String txtBreakByEmp3;
  final String txtZBRef1;
  final String txtZBRef2;
  final String txtBoardingOfficer1;
  final String txtBoardingOfficer2;
  final String txtAmount1;
  final String txtAmount2;
  final String txtPortChargeRef1;
  final String txtPortCharges;
  final String txtForwarding1S1;
  final String txtForwarding1S2;
  final String txtForwarding2S1;
  final String txtForwarding2S2;
  final String txtForwarding3S1;
  final String txtForwarding3S2;

  final String txtProductCode;
  final String txtProductDescription;
  final String txtProductQty;
  final String txtProductSaleRate;
  final String txtProductGst;
  final String txtProductAmount;
  
  final int? pickUpUpdateIndex;
  final int? deliveryUpdateIndex;

  final Map<String, bool> fieldPermission;
  final String? savedMessage;
  final bool isSaved;

  // Vessel suggestions (change vessel-master-and-ptp-schedule). Not part of the save body.
  /// The vessel picked for the loading / off leg; null once the field text changes after the pick.
  final VesselPick? pickedLoading;
  final VesselPick? pickedOff;
  /// A picked PTP call would replace typed dates or SCN: the view asks, then sends VesselFillAnswered.
  final VesselFillQuestion? vesselFillQuestion;
  /// The typed name is close to a known vessel: the view asks once, then sends DidYouMeanAnswered.
  final DidYouMean? didYouMean;
  /// `LEG|TEXT` already asked about, so "Did you mean" is not asked twice for the same text.
  final Set<String> keptSpellings;

  // The question before saving (save_date_checks.dart).
  /// Asked by the view; its answer (SaveDateQuestionAnswered) continues the save.
  final PtpTimeQuestion? saveQuestion;
  /// The PTP call each leg was saved with (`LOADING` / `OFF`), read when an order is opened.
  final Map<String, LegCall> savedLegCalls;
  /// ptpTimeKey as loaded or last answered: nothing is asked while it holds.
  final String? ptpSettledKey;

  /// TR fill from the quotation (change qp1-tr-fill): the note under the items; null when there is none.
  /// Not part of the save body.
  final TrQuoteNote? trQuote;

  SalesOrderAddLoaded({
    this.progress = false, this.showSearch = false,
    this.poPendingRemarks = const [], this.productViewList = const [], this.productIds = const [],
    this.productUpdateIndex, this.pickUpUpdateIndex, this.deliveryUpdateIndex, this.productId = 0,
    this.totalAmount = 0.0, this.taxAmount = 0.0, this.currencyValue = 0.0, this.actualAmount = 0.0, this.coinage = 0.0,
    this.custId = 0, this.statusId = 0, this.jobTypeId = 0, this.lAgentCompanyId = 0, this.lAgentId = 0, this.oAgentCompanyId = 0,
    this.oAgentId = 0, this.sealEmpId1 = 0, this.sealEmpId2 = 0, this.sealEmpId3 = 0, this.breakEmpId1 = 0, this.breakEmpId2 = 0,
    this.breakEmpId3 = 0, this.boardOfficerId1 = 0, this.boardOfficerId2 = 0, this.originId = 0, this.destinationId = 0,
    this.editId = 0, this.loadedMaster = const {}, this.loadedSeaFreight = const {}, this.invoiceNo = '', this.enquiryId = 0, required this.dtpSaleOrderdate, required this.dtpOETAdate, required this.dtpOETBdate,
    required this.dtpOETDdate, required this.dtpLETAdate, required this.dtpLETBdate, required this.dtpLETDdate, required this.dtpFlightTimedate,
    required this.dtpPickUpdate, required this.dtpDeliverydate, required this.dtpWHEntrydate, required this.dtpWHExitdate,
    required this.dtpFW1date, required this.dtpFW2date, required this.dtpFW3date, this.checkBoxValueOETA = false, this.checkBoxValueOETB = false,
    this.checkBoxValueOETD = false, this.checkBoxValueLETA = false, this.checkBoxValueFlightTime = false, this.checkBoxValueLETB = false,
    this.checkBoxValueLETD = false, this.checkBoxValuePickUp = false, this.checkBoxValueDelivery = false, this.checkBoxValueWHEntry = false,
    this.checkBoxValueWHExit = false, this.checkBoxValueFW1 = false, this.checkBoxValueFW2 = false, this.checkBoxValueFW3 = false,
    this.visibleOffVessel = true, this.visibleLoadingVessel = true, this.visibleLETA = true, this.visibleFlightTime = true,
    this.visibleLETB = true, this.visibleLETD = true, this.visibleAWBNo = true, this.visibleBLCopy = true, this.visibleFORWARDING = true,
    this.visibleOrigin = true, this.visibleDestination = true, this.visibleZB = true, this.visibleOETA = true, this.visibleOETB = true,
    this.visibleOETD = true, this.visibleOShippingAgent = true, this.visibleOAgentName = true, this.visibleOScn = true, this.visibleLScn = true,
    this.visibleLShippingAgent = true, this.visibleLAgentName = true, this.visibleLVesselType = true, this.visibleOVesselType = true,
    this.visibleOPort = true, this.visibleLPort = true, this.visibleProductview = false, this.visibleFW1 = false, this.visibleFW2 = false,
    this.visibleFW3 = false, this.visibleGC = false, this.disabledBillType = false, this.disabledAmount1 = false, this.disabledAmount2 = false,
    this.dropdownValue = 'MY', this.dropdownValueTruckSize, this.dropdownValueFW1, this.dropdownValueFW2, this.dropdownValueFW3,
    this.dropdownValueZB1, this.dropdownValueZB2, this.pickUpAddressList = const [], this.pickUpQuantityList = const [],
    this.pickUpWeightList = const [], this.deliveryAddressList = const [], this.deliveryQuantityList = const [],
    this.deliveryWeightList = const [], this.txtJobNo = '', this.txtCustomer = '', this.endCustomerId = 0, this.txtEndCustomer = '', this.loadBy = '', this.boatName = '', this.offLoadBy = '', this.offBoatName = '', this.loadVesselStatus = '', this.offVesselStatus = '', this.clearanceDate = '', this.visibleClearanceDate = false, this.boatNotice = '', this.txtJobType = '',
    this.txtJobStatus = '', this.txtRemarks = '', this.txtDoDescription = '', this.txtWeight = '', this.txtQuantity = '', this.txtTruckSize = '',
    this.txtAWBNo = '', this.txtBLCopy = '', this.txtPTWNo = '', this.txtCommodityType = '', this.txtCargo = '', this.txtLAgentCompany = '',
    this.txtLAgentName = '', this.txtLSCN = '', this.txtLoadingVessel = '', this.txtLPort = '', this.txtLVesselType = '', this.txtOAgentCompany = '',
    this.txtOAgentName = '', this.txtOSCN = '', this.txtOffVessel = '', this.txtOPort = '', this.txtOVesselType = '', this.txtPickUpAddress = '',
    this.txtPickUpQuantity = '', this.txtPickUpWeight = '', this.txtDeliveryAddress = '', this.txtDeliveryQuantity = '',
    this.txtDeliveryWeight = '', this.txtWarehouseAddress = '', this.txtOrigin = '',
    this.txtDestination = '', this.txtSmk1 = '', this.txtSmk2 = '', this.txtSmk3 = '', this.txtENRef1 = '', this.txtENRef2 = '', this.txtENRef3 = '',
    this.txtExRef1 = '', this.txtExRef2 = '', this.txtExRef3 = '', this.txtSealByEmp1 = '', this.txtSealByEmp2 = '', this.txtSealByEmp3 = '',
    this.txtBreakByEmp1 = '', this.txtBreakByEmp2 = '', this.txtBreakByEmp3 = '', this.txtZBRef1 = '', this.txtZBRef2 = '',
    this.txtBoardingOfficer1 = '', this.txtBoardingOfficer2 = '', this.txtAmount1 = '', this.txtAmount2 = '', this.txtPortChargeRef1 = '',
    this.txtPortCharges = '', this.txtForwarding1S1 = '', this.txtForwarding1S2 = '', this.txtForwarding2S1 = '', this.txtForwarding2S2 = '',
    this.txtForwarding3S1 = '', this.txtForwarding3S2 = '', this.txtProductCode = '', this.txtProductDescription = '', this.txtProductQty = '',
    this.txtProductSaleRate = '', this.txtProductGst = '', this.txtProductAmount = '', this.fieldPermission = const {}, this.savedMessage, this.isSaved = false,
    this.pickedLoading, this.pickedOff, this.vesselFillQuestion, this.didYouMean, this.keptSpellings = const {},
    this.saveQuestion, this.savedLegCalls = const {}, this.ptpSettledKey, this.trQuote,
  });

  @override
  List<Object?> get props => [
    progress, showSearch, poPendingRemarks, productViewList.length, productIds, productUpdateIndex, productId, totalAmount, taxAmount, currencyValue, actualAmount, coinage,
    custId, statusId, jobTypeId, editId, enquiryId, dtpSaleOrderdate, dtpLETAdate, dtpLETBdate, dtpLETDdate, dtpOETAdate, dtpOETBdate, dtpOETDdate,
    dtpFlightTimedate, dtpPickUpdate, dtpDeliverydate, dtpWHEntrydate, dtpWHExitdate, dtpFW1date, dtpFW2date, dtpFW3date,
    checkBoxValueOETA, checkBoxValueOETB, checkBoxValueOETD, checkBoxValueLETA, checkBoxValueFlightTime, checkBoxValueLETB, checkBoxValueLETD,
    checkBoxValuePickUp, checkBoxValueDelivery, checkBoxValueWHEntry, checkBoxValueWHExit, checkBoxValueFW1, checkBoxValueFW2, checkBoxValueFW3,
    visibleOffVessel, visibleLoadingVessel, visibleGC, visibleFORWARDING, visibleProductview, visibleFW1, visibleFW2, visibleFW3, disabledBillType,
    dropdownValue, dropdownValueTruckSize, dropdownValueFW1, dropdownValueFW2, dropdownValueFW3, dropdownValueZB1, dropdownValueZB2,
    pickUpAddressList.length, pickUpQuantityList.length, pickUpWeightList.length, deliveryAddressList.length, deliveryQuantityList.length, deliveryWeightList.length,
    txtJobNo, txtCustomer, endCustomerId, txtEndCustomer, loadBy, boatName, offLoadBy, offBoatName, loadVesselStatus, offVesselStatus, clearanceDate, visibleClearanceDate, boatNotice, txtJobType, txtJobStatus, txtRemarks, txtDoDescription, txtWeight, txtQuantity, txtTruckSize,
    txtAWBNo, txtBLCopy, txtPTWNo, txtCommodityType, txtCargo, txtLAgentCompany, txtLAgentName, txtLSCN, txtLoadingVessel,
    txtLPort, txtLVesselType, txtOAgentCompany, txtOAgentName, txtOSCN, txtOffVessel, txtOPort, txtOVesselType, txtPickUpAddress,
    txtPickUpQuantity, txtPickUpWeight, txtDeliveryAddress, txtDeliveryQuantity, txtDeliveryWeight, txtWarehouseAddress, txtOrigin, txtDestination, txtSmk1, txtSmk2,
    txtSmk3, txtENRef1, txtENRef2, txtENRef3, txtExRef1, txtExRef2, txtExRef3, txtSealByEmp1, txtSealByEmp2, txtSealByEmp3,
    txtBreakByEmp1, txtBreakByEmp2, txtBreakByEmp3, txtZBRef1, txtZBRef2, txtBoardingOfficer1, txtBoardingOfficer2, txtAmount1,
    txtAmount2, txtPortChargeRef1, txtPortCharges, txtForwarding1S1, txtForwarding1S2, txtForwarding2S1, txtForwarding2S2,
    txtForwarding3S1, txtForwarding3S2, txtProductCode, txtProductDescription, txtProductQty, txtProductSaleRate, txtProductGst,
    txtProductAmount, fieldPermission, savedMessage, isSaved, pickUpUpdateIndex, deliveryUpdateIndex,
    pickedLoading, pickedOff, vesselFillQuestion, didYouMean, keptSpellings,
    saveQuestion, savedLegCalls, ptpSettledKey, trQuote
  ];

  SalesOrderAddLoaded copyWith({
    bool? progress, bool? showSearch,
    List<String>? poPendingRemarks, List<SaleEditDetailModel>? productViewList, List<int>? productIds, 
    bool clearProductUpdateIndex = false, Object? productUpdateIndex = _sentinel,
    bool clearPickUpUpdateIndex = false, Object? pickUpUpdateIndex = _sentinel,
    bool clearDeliveryUpdateIndex = false, Object? deliveryUpdateIndex = _sentinel,
    int? productId,
    double? totalAmount, double? taxAmount, double? currencyValue, double? actualAmount, double? coinage,
    int? custId, int? statusId, int? jobTypeId, int? lAgentCompanyId, int? lAgentId, int? oAgentCompanyId, int? oAgentId,
    int? sealEmpId1, int? sealEmpId2, int? sealEmpId3, int? breakEmpId1, int? breakEmpId2, int? breakEmpId3,
    int? boardOfficerId1, int? boardOfficerId2, int? originId, int? destinationId, int? editId, Map<String, dynamic>? loadedMaster, Map<String, dynamic>? loadedSeaFreight, String? invoiceNo, int? enquiryId,
    String? dtpSaleOrderdate, String? dtpOETAdate, String? dtpOETBdate, String? dtpOETDdate, String? dtpLETAdate,
    String? dtpLETBdate, String? dtpLETDdate, String? dtpFlightTimedate, String? dtpPickUpdate, String? dtpDeliverydate,
    String? dtpWHEntrydate, String? dtpWHExitdate, String? dtpFW1date, String? dtpFW2date, String? dtpFW3date,
    bool? checkBoxValueOETA, bool? checkBoxValueOETB, bool? checkBoxValueOETD, bool? checkBoxValueLETA,
    bool? checkBoxValueFlightTime, bool? checkBoxValueLETB, bool? checkBoxValueLETD, bool? checkBoxValuePickUp,
    bool? checkBoxValueDelivery, bool? checkBoxValueWHEntry, bool? checkBoxValueWHExit, bool? checkBoxValueFW1,
    bool? checkBoxValueFW2, bool? checkBoxValueFW3, bool? visibleOffVessel, bool? visibleLoadingVessel,
    bool? visibleLETA, bool? visibleFlightTime, bool? visibleLETB, bool? visibleLETD, bool? visibleAWBNo,
    bool? visibleBLCopy, bool? visibleFORWARDING, bool? visibleOrigin, bool? visibleDestination, bool? visibleZB,
    bool? visibleOETA, bool? visibleOETB, bool? visibleOETD, bool? visibleOShippingAgent, bool? visibleOAgentName,
    bool? visibleOScn, bool? visibleLScn, bool? visibleLShippingAgent, bool? visibleLAgentName, bool? visibleLVesselType,
    bool? visibleOVesselType, bool? visibleOPort, bool? visibleLPort, bool? visibleProductview, bool? visibleFW1,
    bool? visibleFW2, bool? visibleFW3, bool? visibleGC, bool? disabledBillType, bool? disabledAmount1, bool? disabledAmount2,
    String? dropdownValue, Object? dropdownValueTruckSize = _sentinel, Object? dropdownValueFW1 = _sentinel,
    Object? dropdownValueFW2 = _sentinel, Object? dropdownValueFW3 = _sentinel, Object? dropdownValueZB1 = _sentinel,
    Object? dropdownValueZB2 = _sentinel, List<dynamic>? pickUpAddressList, List<dynamic>? pickUpQuantityList, List<dynamic>? pickUpWeightList,
    List<dynamic>? deliveryAddressList, List<dynamic>? deliveryQuantityList, List<dynamic>? deliveryWeightList, String? txtJobNo, String? txtCustomer, int? endCustomerId, String? txtEndCustomer, String? loadBy, String? boatName, String? offLoadBy, String? offBoatName, String? loadVesselStatus, String? offVesselStatus, String? clearanceDate, bool? visibleClearanceDate, String? boatNotice,
    String? txtJobType, String? txtJobStatus, String? txtRemarks, String? txtDoDescription, String? txtWeight,
    String? txtQuantity, String? txtTruckSize, String? txtAWBNo, String? txtBLCopy, String? txtPTWNo,
    String? txtCommodityType, String? txtCargo, String? txtLAgentCompany, String? txtLAgentName, String? txtLSCN,
    String? txtLoadingVessel, String? txtLPort, String? txtLVesselType, String? txtOAgentCompany, String? txtOAgentName,
    String? txtOSCN, String? txtOffVessel, String? txtOPort, String? txtOVesselType, String? txtPickUpAddress,
    String? txtPickUpQuantity, String? txtPickUpWeight, String? txtDeliveryAddress, String? txtDeliveryQuantity, String? txtDeliveryWeight, String? txtWarehouseAddress,
    String? txtOrigin, String? txtDestination, String? txtSmk1, String? txtSmk2, String? txtSmk3, String? txtENRef1,
    String? txtENRef2, String? txtENRef3, String? txtExRef1, String? txtExRef2, String? txtExRef3, String? txtSealByEmp1,
    String? txtSealByEmp2, String? txtSealByEmp3, String? txtBreakByEmp1, String? txtBreakByEmp2, String? txtBreakByEmp3,
    String? txtZBRef1, String? txtZBRef2, String? txtBoardingOfficer1, String? txtBoardingOfficer2, String? txtAmount1,
    String? txtAmount2, String? txtPortChargeRef1, String? txtPortCharges, String? txtForwarding1S1, String? txtForwarding1S2,
    String? txtForwarding2S1, String? txtForwarding2S2, String? txtForwarding3S1, String? txtForwarding3S2,
    String? txtProductCode, String? txtProductDescription, String? txtProductQty, String? txtProductSaleRate,
    String? txtProductGst, String? txtProductAmount, Map<String, bool>? fieldPermission, Object? savedMessage = _sentinel, bool? isSaved,
    Object? pickedLoading = _sentinel, Object? pickedOff = _sentinel, Object? vesselFillQuestion = _sentinel,
    Object? didYouMean = _sentinel, Set<String>? keptSpellings,
    Object? saveQuestion = _sentinel, Map<String, LegCall>? savedLegCalls,
    Object? ptpSettledKey = _sentinel, Object? trQuote = _sentinel,
  }) {
    return SalesOrderAddLoaded(
      progress: progress ?? this.progress, showSearch: showSearch ?? this.showSearch,
      poPendingRemarks: poPendingRemarks ?? this.poPendingRemarks, productViewList: productViewList ?? this.productViewList,
      productIds: productIds ?? this.productIds,
      productUpdateIndex: clearProductUpdateIndex ? null : (identical(productUpdateIndex, _sentinel) ? this.productUpdateIndex : productUpdateIndex as int?),
      pickUpUpdateIndex: clearPickUpUpdateIndex ? null : (identical(pickUpUpdateIndex, _sentinel) ? this.pickUpUpdateIndex : pickUpUpdateIndex as int?),
      deliveryUpdateIndex: clearDeliveryUpdateIndex ? null : (identical(deliveryUpdateIndex, _sentinel) ? this.deliveryUpdateIndex : deliveryUpdateIndex as int?),
      productId: productId ?? this.productId, totalAmount: totalAmount ?? this.totalAmount, taxAmount: taxAmount ?? this.taxAmount,
      currencyValue: currencyValue ?? this.currencyValue, actualAmount: actualAmount ?? this.actualAmount, coinage: coinage ?? this.coinage,
      custId: custId ?? this.custId, statusId: statusId ?? this.statusId, jobTypeId: jobTypeId ?? this.jobTypeId,
      lAgentCompanyId: lAgentCompanyId ?? this.lAgentCompanyId, lAgentId: lAgentId ?? this.lAgentId, oAgentCompanyId: oAgentCompanyId ?? this.oAgentCompanyId,
      oAgentId: oAgentId ?? this.oAgentId, sealEmpId1: sealEmpId1 ?? this.sealEmpId1, sealEmpId2: sealEmpId2 ?? this.sealEmpId2,
      sealEmpId3: sealEmpId3 ?? this.sealEmpId3, breakEmpId1: breakEmpId1 ?? this.breakEmpId1, breakEmpId2: breakEmpId2 ?? this.breakEmpId2,
      breakEmpId3: breakEmpId3 ?? this.breakEmpId3, boardOfficerId1: boardOfficerId1 ?? this.boardOfficerId1,
      boardOfficerId2: boardOfficerId2 ?? this.boardOfficerId2, originId: originId ?? this.originId, destinationId: destinationId ?? this.destinationId,
      editId: editId ?? this.editId, loadedMaster: loadedMaster ?? this.loadedMaster, loadedSeaFreight: loadedSeaFreight ?? this.loadedSeaFreight, invoiceNo: invoiceNo ?? this.invoiceNo, enquiryId: enquiryId ?? this.enquiryId, dtpSaleOrderdate: dtpSaleOrderdate ?? this.dtpSaleOrderdate,
      dtpOETAdate: dtpOETAdate ?? this.dtpOETAdate, dtpOETBdate: dtpOETBdate ?? this.dtpOETBdate, dtpOETDdate: dtpOETDdate ?? this.dtpOETDdate,
      dtpLETAdate: dtpLETAdate ?? this.dtpLETAdate, dtpLETBdate: dtpLETBdate ?? this.dtpLETBdate, dtpLETDdate: dtpLETDdate ?? this.dtpLETDdate,
      dtpFlightTimedate: dtpFlightTimedate ?? this.dtpFlightTimedate, dtpPickUpdate: dtpPickUpdate ?? this.dtpPickUpdate,
      dtpDeliverydate: dtpDeliverydate ?? this.dtpDeliverydate, dtpWHEntrydate: dtpWHEntrydate ?? this.dtpWHEntrydate,
      dtpWHExitdate: dtpWHExitdate ?? this.dtpWHExitdate, dtpFW1date: dtpFW1date ?? this.dtpFW1date, dtpFW2date: dtpFW2date ?? this.dtpFW2date,
      dtpFW3date: dtpFW3date ?? this.dtpFW3date, checkBoxValueOETA: checkBoxValueOETA ?? this.checkBoxValueOETA,
      checkBoxValueOETB: checkBoxValueOETB ?? this.checkBoxValueOETB, checkBoxValueOETD: checkBoxValueOETD ?? this.checkBoxValueOETD,
      checkBoxValueLETA: checkBoxValueLETA ?? this.checkBoxValueLETA, checkBoxValueFlightTime: checkBoxValueFlightTime ?? this.checkBoxValueFlightTime,
      checkBoxValueLETB: checkBoxValueLETB ?? this.checkBoxValueLETB, checkBoxValueLETD: checkBoxValueLETD ?? this.checkBoxValueLETD,
      checkBoxValuePickUp: checkBoxValuePickUp ?? this.checkBoxValuePickUp, checkBoxValueDelivery: checkBoxValueDelivery ?? this.checkBoxValueDelivery,
      checkBoxValueWHEntry: checkBoxValueWHEntry ?? this.checkBoxValueWHEntry, checkBoxValueWHExit: checkBoxValueWHExit ?? this.checkBoxValueWHExit,
      checkBoxValueFW1: checkBoxValueFW1 ?? this.checkBoxValueFW1, checkBoxValueFW2: checkBoxValueFW2 ?? this.checkBoxValueFW2,
      checkBoxValueFW3: checkBoxValueFW3 ?? this.checkBoxValueFW3, visibleOffVessel: visibleOffVessel ?? this.visibleOffVessel,
      visibleLoadingVessel: visibleLoadingVessel ?? this.visibleLoadingVessel, visibleLETA: visibleLETA ?? this.visibleLETA,
      visibleFlightTime: visibleFlightTime ?? this.visibleFlightTime, visibleLETB: visibleLETB ?? this.visibleLETB,
      visibleLETD: visibleLETD ?? this.visibleLETD, visibleAWBNo: visibleAWBNo ?? this.visibleAWBNo, visibleBLCopy: visibleBLCopy ?? this.visibleBLCopy,
      visibleFORWARDING: visibleFORWARDING ?? this.visibleFORWARDING, visibleOrigin: visibleOrigin ?? this.visibleOrigin,
      visibleDestination: visibleDestination ?? this.visibleDestination, visibleZB: visibleZB ?? this.visibleZB,
      visibleOETA: visibleOETA ?? this.visibleOETA, visibleOETB: visibleOETB ?? this.visibleOETB, visibleOETD: visibleOETD ?? this.visibleOETD,
      visibleOShippingAgent: visibleOShippingAgent ?? this.visibleOShippingAgent, visibleOAgentName: visibleOAgentName ?? this.visibleOAgentName,
      visibleOScn: visibleOScn ?? this.visibleOScn, visibleLScn: visibleLScn ?? this.visibleLScn, visibleLShippingAgent: visibleLShippingAgent ?? this.visibleLShippingAgent,
      visibleLAgentName: visibleLAgentName ?? this.visibleLAgentName, visibleLVesselType: visibleLVesselType ?? this.visibleLVesselType,
      visibleOVesselType: visibleOVesselType ?? this.visibleOVesselType, visibleOPort: visibleOPort ?? this.visibleOPort,
      visibleLPort: visibleLPort ?? this.visibleLPort, visibleProductview: visibleProductview ?? this.visibleProductview,
      visibleFW1: visibleFW1 ?? this.visibleFW1, visibleFW2: visibleFW2 ?? this.visibleFW2, visibleFW3: visibleFW3 ?? this.visibleFW3,
      visibleGC: visibleGC ?? this.visibleGC, disabledBillType: disabledBillType ?? this.disabledBillType,
      disabledAmount1: disabledAmount1 ?? this.disabledAmount1, disabledAmount2: disabledAmount2 ?? this.disabledAmount2,
      dropdownValue: dropdownValue ?? this.dropdownValue,
      dropdownValueTruckSize: identical(dropdownValueTruckSize, _sentinel) ? this.dropdownValueTruckSize : dropdownValueTruckSize as String?,
      dropdownValueFW1: identical(dropdownValueFW1, _sentinel) ? this.dropdownValueFW1 : dropdownValueFW1 as String?,
      dropdownValueFW2: identical(dropdownValueFW2, _sentinel) ? this.dropdownValueFW2 : dropdownValueFW2 as String?,
      dropdownValueFW3: identical(dropdownValueFW3, _sentinel) ? this.dropdownValueFW3 : dropdownValueFW3 as String?,
      dropdownValueZB1: identical(dropdownValueZB1, _sentinel) ? this.dropdownValueZB1 : dropdownValueZB1 as String?,
      dropdownValueZB2: identical(dropdownValueZB2, _sentinel) ? this.dropdownValueZB2 : dropdownValueZB2 as String?,
      pickUpAddressList: pickUpAddressList ?? this.pickUpAddressList, pickUpQuantityList: pickUpQuantityList ?? this.pickUpQuantityList,
      pickUpWeightList: pickUpWeightList ?? this.pickUpWeightList, deliveryAddressList: deliveryAddressList ?? this.deliveryAddressList,
      deliveryQuantityList: deliveryQuantityList ?? this.deliveryQuantityList, deliveryWeightList: deliveryWeightList ?? this.deliveryWeightList,
      txtJobNo: txtJobNo ?? this.txtJobNo, txtCustomer: txtCustomer ?? this.txtCustomer,
      endCustomerId: endCustomerId ?? this.endCustomerId, txtEndCustomer: txtEndCustomer ?? this.txtEndCustomer,
      loadBy: loadBy ?? this.loadBy, boatName: boatName ?? this.boatName, offLoadBy: offLoadBy ?? this.offLoadBy, offBoatName: offBoatName ?? this.offBoatName, loadVesselStatus: loadVesselStatus ?? this.loadVesselStatus, offVesselStatus: offVesselStatus ?? this.offVesselStatus, clearanceDate: clearanceDate ?? this.clearanceDate, visibleClearanceDate: visibleClearanceDate ?? this.visibleClearanceDate,
      // a notice is shown once: every later state drops it unless it sets a new one
      boatNotice: boatNotice ?? '',
      txtJobType: txtJobType ?? this.txtJobType, txtJobStatus: txtJobStatus ?? this.txtJobStatus, txtRemarks: txtRemarks ?? this.txtRemarks, txtDoDescription: txtDoDescription ?? this.txtDoDescription,
      txtWeight: txtWeight ?? this.txtWeight, txtQuantity: txtQuantity ?? this.txtQuantity, txtTruckSize: txtTruckSize ?? this.txtTruckSize,
      txtAWBNo: txtAWBNo ?? this.txtAWBNo, txtBLCopy: txtBLCopy ?? this.txtBLCopy, txtPTWNo: txtPTWNo ?? this.txtPTWNo,
      txtCommodityType: txtCommodityType ?? this.txtCommodityType, txtCargo: txtCargo ?? this.txtCargo, txtLAgentCompany: txtLAgentCompany ?? this.txtLAgentCompany, txtLAgentName: txtLAgentName ?? this.txtLAgentName, txtLSCN: txtLSCN ?? this.txtLSCN,
      txtLoadingVessel: txtLoadingVessel ?? this.txtLoadingVessel, txtLPort: txtLPort ?? this.txtLPort, txtLVesselType: txtLVesselType ?? this.txtLVesselType, txtOAgentCompany: txtOAgentCompany ?? this.txtOAgentCompany, txtOAgentName: txtOAgentName ?? this.txtOAgentName,
      txtOSCN: txtOSCN ?? this.txtOSCN, txtOffVessel: txtOffVessel ?? this.txtOffVessel, txtOPort: txtOPort ?? this.txtOPort, txtOVesselType: txtOVesselType ?? this.txtOVesselType, txtPickUpAddress: txtPickUpAddress ?? this.txtPickUpAddress,
      txtPickUpQuantity: txtPickUpQuantity ?? this.txtPickUpQuantity, txtPickUpWeight: txtPickUpWeight ?? this.txtPickUpWeight, txtDeliveryAddress: txtDeliveryAddress ?? this.txtDeliveryAddress, txtDeliveryQuantity: txtDeliveryQuantity ?? this.txtDeliveryQuantity, txtDeliveryWeight: txtDeliveryWeight ?? this.txtDeliveryWeight, txtWarehouseAddress: txtWarehouseAddress ?? this.txtWarehouseAddress,
      txtOrigin: txtOrigin ?? this.txtOrigin, txtDestination: txtDestination ?? this.txtDestination, txtSmk1: txtSmk1 ?? this.txtSmk1, txtSmk2: txtSmk2 ?? this.txtSmk2, txtSmk3: txtSmk3 ?? this.txtSmk3, txtENRef1: txtENRef1 ?? this.txtENRef1,
      txtENRef2: txtENRef2 ?? this.txtENRef2, txtENRef3: txtENRef3 ?? this.txtENRef3, txtExRef1: txtExRef1 ?? this.txtExRef1, txtExRef2: txtExRef2 ?? this.txtExRef2, txtExRef3: txtExRef3 ?? this.txtExRef3, txtSealByEmp1: txtSealByEmp1 ?? this.txtSealByEmp1,
      txtSealByEmp2: txtSealByEmp2 ?? this.txtSealByEmp2, txtSealByEmp3: txtSealByEmp3 ?? this.txtSealByEmp3, txtBreakByEmp1: txtBreakByEmp1 ?? this.txtBreakByEmp1, txtBreakByEmp2: txtBreakByEmp2 ?? this.txtBreakByEmp2, txtBreakByEmp3: txtBreakByEmp3 ?? this.txtBreakByEmp3,
      txtZBRef1: txtZBRef1 ?? this.txtZBRef1, txtZBRef2: txtZBRef2 ?? this.txtZBRef2, txtBoardingOfficer1: txtBoardingOfficer1 ?? this.txtBoardingOfficer1, txtBoardingOfficer2: txtBoardingOfficer2 ?? this.txtBoardingOfficer2, txtAmount1: txtAmount1 ?? this.txtAmount1,
      txtAmount2: txtAmount2 ?? this.txtAmount2, txtPortChargeRef1: txtPortChargeRef1 ?? this.txtPortChargeRef1, txtPortCharges: txtPortCharges ?? this.txtPortCharges, txtForwarding1S1: txtForwarding1S1 ?? this.txtForwarding1S1, txtForwarding1S2: txtForwarding1S2 ?? this.txtForwarding1S2,
      txtForwarding2S1: txtForwarding2S1 ?? this.txtForwarding2S1, txtForwarding2S2: txtForwarding2S2 ?? this.txtForwarding2S2, txtForwarding3S1: txtForwarding3S1 ?? this.txtForwarding3S1, txtForwarding3S2: txtForwarding3S2 ?? this.txtForwarding3S2,
      txtProductCode: txtProductCode ?? this.txtProductCode, txtProductDescription: txtProductDescription ?? this.txtProductDescription, txtProductQty: txtProductQty ?? this.txtProductQty, txtProductSaleRate: txtProductSaleRate ?? this.txtProductSaleRate,
      txtProductGst: txtProductGst ?? this.txtProductGst, txtProductAmount: txtProductAmount ?? this.txtProductAmount, fieldPermission: fieldPermission ?? this.fieldPermission,
      savedMessage: identical(savedMessage, _sentinel) ? this.savedMessage : savedMessage as String?, isSaved: isSaved ?? this.isSaved,
      pickedLoading: identical(pickedLoading, _sentinel) ? this.pickedLoading : pickedLoading as VesselPick?,
      pickedOff: identical(pickedOff, _sentinel) ? this.pickedOff : pickedOff as VesselPick?,
      vesselFillQuestion: identical(vesselFillQuestion, _sentinel) ? this.vesselFillQuestion : vesselFillQuestion as VesselFillQuestion?,
      didYouMean: identical(didYouMean, _sentinel) ? this.didYouMean : didYouMean as DidYouMean?,
      keptSpellings: keptSpellings ?? this.keptSpellings,
      saveQuestion: identical(saveQuestion, _sentinel) ? this.saveQuestion : saveQuestion as PtpTimeQuestion?,
      savedLegCalls: savedLegCalls ?? this.savedLegCalls,
      ptpSettledKey: identical(ptpSettledKey, _sentinel) ? this.ptpSettledKey : ptpSettledKey as String?,
      trQuote: identical(trQuote, _sentinel) ? this.trQuote : trQuote as TrQuoteNote?,
    );
  }
}