import 'package:maleva/core/charges_check/charges_hint_api.dart';
import 'package:maleva/core/models/shared/sale_edit_detail_model.dart';
import 'package:maleva/core/vessel_master/vessel_master_models.dart';

abstract class SalesOrderAddEvent {}

/// Opens the form: a new order, the order [saleOrderId] or job number [saleOrderNo]
/// (read from Java), or a new order filled from an [enquiry] row.
class StartupSalesOrderAdd extends SalesOrderAddEvent {
  final int saleOrderId;
  final int saleOrderNo;
  final Map<String, dynamic>? enquiry;
  StartupSalesOrderAdd({this.saleOrderId = 0, this.saleOrderNo = 0, this.enquiry});
}

/// [seaFreight]: the sea freight card's values for a sea freight job (null = not sent, the server keeps what is stored).
class SaveSalesOrderEvent extends SalesOrderAddEvent { final Map<String, dynamic>? seaFreight; SaveSalesOrderEvent({this.seaFreight}); }
class UpdateTextField extends SalesOrderAddEvent { final String field; final String value; UpdateTextField(this.field, this.value); }
class UpdateDropdown extends SalesOrderAddEvent { final String field; final String? value; UpdateDropdown(this.field, this.value); }
class UpdateCheckbox extends SalesOrderAddEvent { final String field; final bool value; UpdateCheckbox(this.field, this.value); }
class UpdateDate extends SalesOrderAddEvent { final String field; final String value; UpdateDate(this.field, this.value); }

class CustomerSelected extends SalesOrderAddEvent { final String name; final int id; CustomerSelected(this.name, this.id); }
/// The customer's own customer, picked or added in the end customer sheet; id 0 clears it.
class EndCustomerSelected extends SalesOrderAddEvent { final String name; final int id; EndCustomerSelected(this.name, this.id); }
class JobTypeSelected extends SalesOrderAddEvent { final String name; final int id; JobTypeSelected(this.name, this.id); }
class JobStatusSelected extends SalesOrderAddEvent { final String name; final int id; JobStatusSelected(this.name, this.id); }
class LAgentCompanySelected extends SalesOrderAddEvent { final String name; final int id; LAgentCompanySelected(this.name, this.id); }
class LAgentSelected extends SalesOrderAddEvent { final String name; final int id; LAgentSelected(this.name, this.id); }
class OAgentCompanySelected extends SalesOrderAddEvent { final String name; final int id; OAgentCompanySelected(this.name, this.id); }
class OAgentSelected extends SalesOrderAddEvent { final String name; final int id; OAgentSelected(this.name, this.id); }
class SealEmp1Selected extends SalesOrderAddEvent { final String name; final int id; final bool isBreak; SealEmp1Selected(this.name, this.id, {this.isBreak = false}); }
class SealEmp2Selected extends SalesOrderAddEvent { final String name; final int id; final bool isBreak; SealEmp2Selected(this.name, this.id, {this.isBreak = false}); }
class SealEmp3Selected extends SalesOrderAddEvent { final String name; final int id; final bool isBreak; SealEmp3Selected(this.name, this.id, {this.isBreak = false}); }
class BoardingOfficer1Selected extends SalesOrderAddEvent { final String name; final int id; BoardingOfficer1Selected(this.name, this.id); }
class BoardingOfficer2Selected extends SalesOrderAddEvent { final String name; final int id; BoardingOfficer2Selected(this.name, this.id); }
class CommoditySelected extends SalesOrderAddEvent { final String name; CommoditySelected(this.name); }
class CargoSelected extends SalesOrderAddEvent { final String name; CargoSelected(this.name); }
class LPortSelected extends SalesOrderAddEvent { final String name; LPortSelected(this.name); }
class OPortSelected extends SalesOrderAddEvent { final String name; OPortSelected(this.name); }
class LVesselTypeSelected extends SalesOrderAddEvent { final String name; LVesselTypeSelected(this.name); }
class OVesselTypeSelected extends SalesOrderAddEvent { final String name; OVesselTypeSelected(this.name); }
class OriginSelected extends SalesOrderAddEvent { final String name; final int id; OriginSelected(this.name, this.id); }
class DestinationSelected extends SalesOrderAddEvent { final String name; final int id; DestinationSelected(this.name, this.id); }
class PickUpAddressSelected extends SalesOrderAddEvent { final String address; PickUpAddressSelected(this.address); }
class DeliveryAddressSelected extends SalesOrderAddEvent { final String address; DeliveryAddressSelected(this.address); }
class WarehouseAddressSelected extends SalesOrderAddEvent { final String address; WarehouseAddressSelected(this.address); }

// Vessel suggestions (change vessel-master-and-ptp-schedule). [leg] is VesselLeg.loading or VesselLeg.off.

/// A suggestion was picked: sets that leg's name and, with a PTP [call], its ETA, ETD and SCN
/// (asking first when the leg already has different ones).
class VesselPicked extends SalesOrderAddEvent { final String leg; final VesselSuggestion vessel; final PtpCall? call; VesselPicked(this.leg, this.vessel, {this.call}); }
/// The answer to SalesOrderAddLoaded.vesselFillQuestion: [replace] PTP's values over the typed ones, or keep them.
class VesselFillAnswered extends SalesOrderAddEvent { final bool replace; VesselFillAnswered(this.replace); }
/// The user left a vessel field: the close-spelling check runs.
class VesselFieldLeft extends SalesOrderAddEvent { final String leg; VesselFieldLeft(this.leg); }
/// The answer to SalesOrderAddLoaded.didYouMean: [useSuggestion] or keep my spelling.
class DidYouMeanAnswered extends SalesOrderAddEvent { final bool useSuggestion; DidYouMeanAnswered(this.useSuggestion); }
/// The answer to SalesOrderAddLoaded.saveQuestion: [change] to PTP's times, or keep the user's. Either way
/// the save then continues.
class SaveDateQuestionAnswered extends SalesOrderAddEvent { final bool change; SaveDateQuestionAnswered(this.change); }

class AddProduct extends SalesOrderAddEvent {}
class UpdateProduct extends SalesOrderAddEvent { final int index; UpdateProduct(this.index); }
class RemoveProduct extends SalesOrderAddEvent { final int index; RemoveProduct(this.index); }
class PrepareProductEdit extends SalesOrderAddEvent { final int index; PrepareProductEdit(this.index); }
class ProductSelected extends SalesOrderAddEvent { final String name; final String code; final int id; ProductSelected(this.name, this.code, this.id); }
class ClearProduct extends SalesOrderAddEvent {}

/// The item sheet's Save (change sale-order-review-before-save): one line added ([index] null) or replaced, priced
/// the same way as the old dialog (qty × rate, plus GST % when given).
class SaveProductLine extends SalesOrderAddEvent {
  final int? index;
  final int productId;
  final String code;
  final String name;
  final double qty;
  final double rate;
  final double gst;
  SaveProductLine({this.index, required this.productId, required this.code, required this.name, required this.qty,
      required this.rate, required this.gst});
}

/// The item card showed the customer's rates for a charge (kept for the rate log sent after the save).
class RatesShown extends SalesOrderAddEvent {
  final ItemRates rates;
  RatesShown(this.rates);
}

/// A rate chip was tapped: 1-3 = which suggestion, 4 = the quoted price.
class RateChosen extends SalesOrderAddEvent {
  final int itemId;
  final int choice;
  RateChosen(this.itemId, this.choice);
}

/// Undo of a removed line: puts it back at [index].
class RestoreProduct extends SalesOrderAddEvent {
  final int index;
  final SaleEditDetailModel line;
  final int productId;
  RestoreProduct(this.index, this.line, this.productId);
}
class KeyPress extends SalesOrderAddEvent { final String key; final String activeField; KeyPress(this.key, this.activeField); }

class AddPickUpAddress extends SalesOrderAddEvent {}
class AddDeliveryAddress extends SalesOrderAddEvent {}
class RemovePickUpAddress extends SalesOrderAddEvent { final int index; RemovePickUpAddress(this.index); }
class RemoveDeliveryAddress extends SalesOrderAddEvent { final int index; RemoveDeliveryAddress(this.index); }
class SelectPickUpFromList extends SalesOrderAddEvent { final int index; SelectPickUpFromList(this.index); }
class SelectDeliveryFromList extends SalesOrderAddEvent { final int index; SelectDeliveryFromList(this.index); }

class ToggleProductView extends SalesOrderAddEvent {}
class ToggleFW1 extends SalesOrderAddEvent {}
class ToggleFW2 extends SalesOrderAddEvent {}
class ToggleFW3 extends SalesOrderAddEvent {}
class BillTypeChanged extends SalesOrderAddEvent { final String value; BillTypeChanged(this.value); }
/// Berth or Boat on one side: [off] false = loading vessel, true = off vessel; [value] 'BERTH', 'BOAT' or '' (cleared).
class BerthOrBoatSelected extends SalesOrderAddEvent { final bool off; final String value; BerthOrBoatSelected({required this.off, required this.value}); }
/// Whose boat on one side: 'MALEVA', 'AGENT' or '' (cleared).
// TR fill from the quotation (change qp1-tr-fill).
/// Asks the quotation for the TR job on the screen (sent by the bloc itself when the job's customer,
/// route, quantity, truck size, weight or bill type changes).
class TrQuoteAsk extends SalesOrderAddEvent {}
/// Undo on the note: puts back what the fill changed.
class TrQuoteUndo extends SalesOrderAddEvent {}
/// "Use" on the note: sets the quoted rate and trucks on the transport line (or adds it).
/// With [rate]: the rate the last jobs were billed instead of the quoted one.
class TrQuoteUse extends SalesOrderAddEvent { final double? rate; TrQuoteUse([this.rate]); }
/// One of the route's other quoted lines (seal, pass paper ...), added on a tap.
class TrQuoteAddExtra extends SalesOrderAddEvent { final int itemId; final double rate; final String name; TrQuoteAddExtra(this.itemId, this.rate, this.name); }

/// The Clearance Date was picked ('yyyy-MM-dd') or cleared ('').
class ClearanceDateSelected extends SalesOrderAddEvent { final String value; ClearanceDateSelected(this.value); }
class VesselStatusSelected extends SalesOrderAddEvent { final bool off; final String value; VesselStatusSelected({required this.off, required this.value}); }
class BoatNameSelected extends SalesOrderAddEvent { final bool off; final String value; BoatNameSelected({required this.off, required this.value}); }

// ════════════════════════════════════════════════════