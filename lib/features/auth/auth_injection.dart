import 'package:maleva/features/cs_job_board/cs_board_api.dart';
import 'package:maleva/core/forwarding_leader/leader_api.dart';
import 'package:maleva/core/sale_order/job_handling_api.dart';
import 'package:maleva/core/sea_freight/sea_freight_api.dart';
import 'package:maleva/features/dashboard/month_jobs/month_jobs_api.dart';
import 'package:maleva/core/access/screen_access_api.dart';
import 'package:get_it/get_it.dart';
import 'package:maleva/core/dashboard/dashboard_api.dart';
import 'package:maleva/core/employee/email_inbox_api.dart';
import 'package:maleva/core/enquiry/enquiry_api.dart';
import 'package:maleva/core/employee/employee_api.dart';
import 'package:maleva/core/employee/google_review_api.dart';
import 'package:maleva/core/files/attachments_api.dart';
import 'package:maleva/core/purchase_request/purchase_request_api.dart';
import 'package:maleva/core/safety/safety_equipment_api.dart';
import 'package:maleva/core/fleet/expiry_api.dart';
import 'package:maleva/core/fleet/fleet_maintenance_api.dart';
import 'package:maleva/core/fleet/license_master_api.dart';
import 'package:maleva/core/fleet/gps_api.dart';
import 'package:maleva/core/fleet/truck_entries_api.dart';
import 'package:maleva/core/fuel/fuel_entry_api.dart';
import 'package:maleva/core/fuel/fuel_transfer_api.dart';
import 'package:maleva/core/job_order/job_order_api.dart';
import 'package:maleva/core/planning/planning_api.dart';
import 'package:maleva/core/planning/vessel_planning_api.dart';
import 'package:maleva/core/rti/rti_api.dart';
import 'package:maleva/core/rti/rti_entry_api.dart';
import 'package:maleva/core/employee/leave_api.dart';
import 'package:maleva/features/vessel_schedule/vessel_schedule_api.dart';
import 'package:maleva/core/lookups/customer_api.dart';
import 'package:maleva/features/tr_job_target/tr_job_target_api.dart';
import 'package:maleva/features/daily_report/daily_report_api.dart';
import 'package:maleva/core/lookups/job_type_api.dart';
import 'package:maleva/core/lookups/job_status_api.dart';
import 'package:maleva/core/lookups/agent_api.dart';
import 'package:maleva/core/lookups/product_api.dart';
import 'package:maleva/core/lookups/address_api.dart';
import 'package:maleva/core/fleet/truck_api.dart';
import 'package:maleva/core/fleet/outside_carrier_api.dart';
import 'package:maleva/core/reports/transaction_report_api.dart';
import 'package:maleva/core/finance/bills_order_api.dart';
import 'package:maleva/core/employee/forwarding_salary_api.dart';
import 'package:maleva/core/employee/boarding_salary_api.dart';
import 'package:maleva/core/sale_order/cargo_inventory_api.dart';
import 'package:maleva/core/fleet/driver_api.dart';
import 'package:maleva/core/lookups/location_api.dart';
import 'package:maleva/core/finance/petty_cash_api.dart';
import 'package:maleva/core/sale_order/sale_order_api.dart';
import 'package:maleva/core/end_customer/end_customer_api.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/core/stock/stock_in_api.dart';
import 'package:maleva/core/network/java_api_client.dart';
import 'package:maleva/core/router/app_router.dart';
import 'package:maleva/core/session/session_token_store.dart';
import 'package:maleva/core/mailmonitor/mail_monitor_api.dart';
import 'package:maleva/core/employee_notifications/employee_notifications_api.dart';
import 'package:maleva/features/notifications/notification_summary_cubit.dart';
import 'package:maleva/core/vessel_changes/vessel_changes_api.dart';
import 'package:maleva/core/vessel_master/vessel_master_api.dart';
import 'package:maleva/core/quoted_prices/quoted_prices_api.dart';
import 'package:maleva/core/charges_check/charges_hint_api.dart';
import 'package:maleva/features/auth/data/mobile_auth_api.dart';
import 'package:maleva/features/ask_maleva/ask_maleva_api.dart';
import 'package:maleva/features/auth/data/session_service.dart';
import 'package:maleva/features/auth/data/session_writer.dart';
import 'package:maleva/features/truck_driver_details/truck_driver_details_api.dart';
import 'package:maleva/features/limited_home/limited_access_api.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/core/zb_paper/zb_paper_api.dart';
import 'package:maleva/features/berth_alarm/berth_alarm_api.dart';

/// The Java session: encrypted token store, the Java client, sign-in /
/// restore / sign-out. Additive - no existing registration changes.
void registerAuthModule(GetIt sl) {
  sl.registerLazySingleton<SessionTokenStore>(() => SessionTokenStore(const PlatformSecureKeyValueStore()));
  sl.registerLazySingleton<JavaApiClient>(() => JavaApiClient(sl<SessionTokenStore>()));
  sl.registerLazySingleton<MobileAuthApi>(() => MobileAuthApi(sl<JavaApiClient>()));
  // the dashboard numbers (the web's /api/dashboard)
  sl.registerLazySingleton<DashboardApi>(() => DashboardApi(sl<JavaApiClient>().dio));
  // the month's jobs by status for the CEO / Super Admin (the shared /api/dashboard/month-jobs; change mjs1)
  sl.registerLazySingleton<MonthJobsApi>(
      () => MonthJobsApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // stock-in entry (the shared /api/stock-ins)
  sl.registerLazySingleton<StockInApi>(() => StockInApi(sl<JavaApiClient>().dio));
  // sale orders (the shared /api/sale-orders and friends)
  sl.registerLazySingleton<SaleOrderApi>(
      () => SaleOrderApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // how CS handles a job: history, cancel reason, Handled by, CS workload (the shared /api/sale-orders; js1-js4)
  sl.registerLazySingleton<JobHandlingApi>(() => JobHandlingApi(sl<JavaApiClient>().dio));
  // sea freight FCL / LCL job types (the shared /api/sale-orders/sea-freight; change sea-freight-fcl-lcl)
  sl.registerLazySingleton<SeaFreightApi>(() => SeaFreightApi(sl<JavaApiClient>().dio));
  // the vessel berth alarm's ring screen (the shared /api/vessel-berth-alarms; change vessel-berth-alarm)
  sl.registerLazySingleton<BerthAlarmApi>(() => BerthAlarmApi(sl<JavaApiClient>().dio));
  // the sale order's end customer (the shared /api/end-customers; change sale-order-end-customer)
  sl.registerLazySingleton<EndCustomerApi>(() => EndCustomerApi(sl<JavaApiClient>().dio));
  // Ask Maleva (the shared /api/ask-maleva; change ask-maleva)
  sl.registerLazySingleton<AskMalevaApi>(
      () => AskMalevaApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // vessel master and PTP vessel changes (the shared /api/vessel-masters and /api/vessel-changes;
  // change vessel-master-and-ptp-schedule)
  sl.registerLazySingleton<VesselMasterApi>(() => VesselMasterApi(sl<JavaApiClient>().dio));
  // TR jobs: the transport line from the customer's quotation (the shared /api/quoted-prices; change qp1-tr-fill)
  sl.registerLazySingleton<QuotedPricesApi>(() => QuotedPricesApi(sl<JavaApiClient>().dio));
  // the sale order's review page: charges usually paid on similar jobs (the shared /api/charges-check/hint;
  // change sale-order-review-before-save)
  sl.registerLazySingleton<ChargesHintApi>(() => ChargesHintApi(sl<JavaApiClient>().dio));
  sl.registerLazySingleton<VesselChangesApi>(
      () => VesselChangesApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // the employee's bell (the shared /api/employee-notifications) and the bell/banner summary shared by
  // every dashboard (unread count + open vessel alerts)
  sl.registerLazySingleton<EmployeeNotificationsApi>(() => EmployeeNotificationsApi(sl<JavaApiClient>().dio));
  sl.registerLazySingleton<NotificationSummaryCubit>(
      () => NotificationSummaryCubit(sl<EmployeeNotificationsApi>(), sl<VesselChangesApi>()));
  // transport and vessel planning (the shared /api/planing and /api/vessel-plannings)
  sl.registerLazySingleton<PlanningApi>(
      () => PlanningApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // screen access (VIEW / CREATE / EDIT / DELETE per role, set by the Super Admin)
  sl.registerLazySingleton<ScreenAccessApi>(
      () => ScreenAccessApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  sl.registerLazySingleton<VesselPlanningApi>(
      () => VesselPlanningApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // truck spare parts, summon and spot sale entries (TruckSparePartsApp ported)
  sl.registerLazySingleton<TruckEntriesApi>(
      () => TruckEntriesApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // GPS lists and truck / driver expiry lists (MasterReportApp ported)
  sl.registerLazySingleton<GpsApi>(
      () => GpsApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  sl.registerLazySingleton<ExpiryApi>(
      () => ExpiryApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // HR home + Driver / Truck Maintenance boards (the shared /api/fleet/maintenance-dashboard, /api/home-metrics/people)
  sl.registerLazySingleton<FleetMaintenanceApi>(
      () => FleetMaintenanceApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // HR's License Master (the shared /api/license-master/rows, the web's /LicenseMaster page)
  sl.registerLazySingleton<LicenseMasterApi>(
      () => LicenseMasterApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // the Super Admin's Mailbox Monitor (the shared /api/mail-monitor)
  sl.registerLazySingleton<MailMonitorApi>(
      () => MailMonitorApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // fuel entries (the shared /api/fuel-entries)
  sl.registerLazySingleton<FuelEntryApi>(
      () => FuelEntryApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // fuel transfers truck -> forklift / truck at a port (the shared /api/fuel-transfers, change ft1-fuel-transfer)
  sl.registerLazySingleton<FuelTransferApi>(() => FuelTransferApi(sl<JavaApiClient>().dio));
  // employee pickers (the shared /api/employees and /api/employee-ports)
  sl.registerLazySingleton<EmployeeApi>(
      () => EmployeeApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // enquiries (the shared /api/enquiry-masters list and status)
  sl.registerLazySingleton<EnquiryApi>(
      () => EnquiryApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // the staff email inbox (the shared /api/email-inboxes)
  sl.registerLazySingleton<EmailInboxApi>(
      () => EmailInboxApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // staff Google reviews (the shared /api/google-reviews)
  sl.registerLazySingleton<GoogleReviewApi>(
      () => GoogleReviewApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // RTIs (the shared /api/rti-masters and /api/rti-route-activities)
  sl.registerLazySingleton<RtiApi>(
      () => RtiApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // Forwarding Leader (role 1700): the shared /api/forwarding-leader dashboard + release no check (owner 2026-11-03)
  sl.registerLazySingleton<LeaderApi>(() => LeaderApi(sl<JavaApiClient>().dio));
  // driver salary, receipt balances and the pre-alert PDF (was .NET TransactionReportApp)
  sl.registerLazySingleton<TransactionReportApi>(
      () => TransactionReportApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // bills orders and petty cash (was .NET BIllorderApp)
  sl.registerLazySingleton<BillsOrderApi>(
      () => BillsOrderApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  sl.registerLazySingleton<PettyCashApi>(
      () => PettyCashApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // forwarding salaries (the shared /api/forwarding-salaries/entries)
  sl.registerLazySingleton<ForwardingSalaryApi>(
      () => ForwardingSalaryApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // boarding officers' salary (the shared /api/boarding-settlement/monthly-salary)
  sl.registerLazySingleton<BoardingSalaryApi>(
      () => BoardingSalaryApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // the cargo inventory by port (the shared /api/sale-orders/inventory)
  sl.registerLazySingleton<CargoInventoryApi>(
      () => CargoInventoryApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // drivers (the shared /api/driver-masters/search)
  sl.registerLazySingleton<DriverApi>(
      () => DriverApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // locations (the shared /api/location-master)
  sl.registerLazySingleton<LocationApi>(
      () => LocationApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // the RTI entry form (the shared /api/rti-masters create / update / revise / delete)
  sl.registerLazySingleton<RtiEntryApi>(
      () => RtiEntryApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // leave requests (the shared /api/leave)
  sl.registerLazySingleton<LeaveApi>(
      () => LeaveApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // customer and job type pickers (the shared /api/customers/options, /api/job-type-master/jobtypes)
  sl.registerLazySingleton<CustomerApi>(
      () => CustomerApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // TR Job Target (the shared /api/tr-job-targets)
  sl.registerLazySingleton<TrJobTargetApi>(
      () => TrJobTargetApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // CS Daily Report (the shared /api/daily-reports, rp1)
  sl.registerLazySingleton<DailyReportApi>(() => DailyReportApi(sl<JavaApiClient>().dio));
  // CS Job Board (the shared /api/cs-board, cs-board-v2)
  sl.registerLazySingleton<CsBoardApi>(() => CsBoardApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // Vessel Schedule (the shared /api/vessel-entries and /api/vessel-time-changes)
  sl.registerLazySingleton<VesselScheduleApi>(() => VesselScheduleApi(sl<JavaApiClient>().dio));
  sl.registerLazySingleton<JobTypeApi>(
      () => JobTypeApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // job statuses and job-type steps (the shared job status / job type masters)
  sl.registerLazySingleton<JobStatusApi>(
      () => JobStatusApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // agent and agent company pickers (the shared /api/agents, /api/agent-companies)
  sl.registerLazySingleton<AgentApi>(
      () => AgentApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // the product picker (the shared /api/item-masters/company/{id}/products)
  sl.registerLazySingleton<ProductApi>(
      () => ProductApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // address pickers (the shared /api/addresses)
  sl.registerLazySingleton<AddressApi>(
      () => AddressApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // trucks: the picker list, one truck and its save (the shared /api/truck-combo, /api/truck-masters)
  sl.registerLazySingleton<TruckApi>(
      () => TruckApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // outside truck numbers / outside drivers (the shared /api/outside-vehicles, /api/outside-drivers; fleet D2)
  sl.registerLazySingleton<OutsideCarrierApi>(
      () => OutsideCarrierApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // the Truck & Driver Details sheet (the shared /api/truck-driver-details)
  sl.registerLazySingleton<TruckDriverDetailsApi>(
      () => TruckDriverDetailsApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // job orders (the shared /api/job-orders)
  sl.registerLazySingleton<JobOrderApi>(
      () => JobOrderApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // record attachments (the shared /api/attachments)
  sl.registerLazySingleton<AttachmentsApi>(
      () => AttachmentsApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // safety equipment handover (the shared /api/safety-equipment, form F-ICOP-01)
  sl.registerLazySingleton<SafetyEquipmentApi>(
      () => SafetyEquipmentApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // purchase requests (the shared /api/purchase-requests, the procurement request form)
  sl.registerLazySingleton<PurchaseRequestApi>(
      () => PurchaseRequestApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // a limited role's pages (the shared /api/limited-access/me): the ZB entry home (change warehouse-job-ports)
  sl.registerLazySingleton<LimitedAccessApi>(() => LimitedAccessApi(sl<JavaApiClient>().dio));
  // Warehouse Stock In (the shared /api/warehouse-stock, change ws1-warehouse-stock-in)
  sl.registerLazySingleton<WarehouseStockApi>(
      () => WarehouseStockApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  // ZB paper of a sale order (the shared /api/sale-orders/{id}/zb-paper, change zb-paper-in-app)
  sl.registerLazySingleton<ZbPaperApi>(
      () => ZbPaperApi(sl<JavaApiClient>().dio, companyId: AppPreferences.getComid));
  sl.registerLazySingleton<SessionWriter>(() => SessionWriter(sl<SessionTokenStore>()));
  sl.registerLazySingleton<SessionService>(() {
    final service = SessionService(
      api: sl<MobileAuthApi>(),
      tokens: sl<SessionTokenStore>(),
      writer: sl<SessionWriter>(),
    );
    // a Java call whose session cannot be refreshed any more ends at the login page
    service.attachTo(sl<JavaApiClient>(), onSessionEnded: () => appRouter.go('/login'));
    return service;
  });
}
