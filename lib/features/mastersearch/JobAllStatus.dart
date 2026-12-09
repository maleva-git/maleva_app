import 'package:maleva/core/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/colors/colors.dart' as colour;
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:maleva/features/operations/models/job_all_status_model.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/status_steps.dart';

class JobAllStatus extends StatefulWidget {
  final int Searchby;
  final int SearchId;
  final int JobTypeId;

  /// The job's present status id, given by the sale order form (0 = none yet): the rows then show
  /// the job's steps - a tick on passed ones, "Now", "Next", a step number - and Z-CANCEL / TBA show
  /// "not a step". Null (every other screen) = plain rows, as before.
  final int? currentStatusId;

  const JobAllStatus(
      {super.key,
      required this.Searchby,
      required this.SearchId,
      required this.JobTypeId,
      this.currentStatusId});
  @override
  _JobAllStatusstate createState() {
    return _JobAllStatusstate();
  }
}

class _JobAllStatusstate extends State<JobAllStatus> {
  bool progress = false;
  final txtSearch = TextEditingController();
  List<JobAllStatusModel> filtersearchlist = [];

  @override
  void initState() {
    startup();
    super.initState();
  }
  @override
  void dispose() {
    txtSearch.dispose();
    super.dispose();
  }
  Future startup() async {
    filtersearchlist.clear();
    filtersearchlist.addAll(AppGlobals.JobAllStatusList);
    setState(() {
      progress = true;
    });
  }

  void search(value) {
    //keyPress
    String vv = value.toString().toUpperCase();
    if (vv == "") {
      filtersearchlist.clear();
      filtersearchlist.addAll(AppGlobals.JobAllStatusList.toList());
    } else {
      filtersearchlist.clear();
      filtersearchlist.addAll(AppGlobals.JobAllStatusList.where((element) =>
              (element.StatusName.toString().contains(vv) ||
                  element.StatusName.toString().contains(vv.toUpperCase())))
          .toList());
    }
  }

  @override
  Widget build(BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    bool isTablet = AppGlobals.MalevaScreen != 1;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: colour.commonColor,
        centerTitle: true,
        title: Text(
          'Job Status',
          style: AppTypography.heading1(color: colour.topAppBarColor),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: colour.topAppBarColor, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: !progress
          ? Center(
              child: SpinKitFoldingCube(color: colour.spinKitColor, size: 35.0),
            )
          : SafeArea(
              child: Center(
                child: Container(
                  width: isTablet ? 600 : width,
                  padding: EdgeInsets.symmetric(
                      horizontal: isTablet ? 20 : 16, vertical: 16),
                  child: Column(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: TextField(
                          controller: txtSearch,
                          textInputAction: TextInputAction.search,
                          textCapitalization: TextCapitalization.characters,
                          style: AppTypography.heading2(color: const Color(0xFF1A2E5A)),
                          decoration: InputDecoration(
                            hintText: 'Search Job Status...',
                            hintStyle: AppTypography.bodyLarge(),
                            prefixIcon: Icon(Icons.search_rounded, color: Colors.grey.shade400),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                          ),
                          onChanged: search,
                          onSubmitted: search,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Expanded(
                        child: filtersearchlist.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.search_off_rounded, size: 64, color: Colors.grey.shade300),
                                    const SizedBox(height: 16),
                                    Text(
                                      'No Job Status Found',
                                      style: AppTypography.heading2(),
                                    ),
                                  ],
                                ),
                              )
                            : ListView.builder(
                                physics: const BouncingScrollPhysics(),
                                itemCount: filtersearchlist.length,
                                itemBuilder: (context, index) {
                                  final item = filtersearchlist[index];
                                  // steps come from the whole list, so searching never changes a step number
                                  final steps = widget.currentStatusId == null
                                      ? null
                                      : statusSteps(AppGlobals.JobAllStatusList, widget.currentStatusId!);
                                  final step = steps?[item.Status];
                                  final offPath = steps != null && isOffPath(item.StatusName.toString());
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.03),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                      border: Border.all(color: Colors.grey.shade100),
                                    ),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () {
                                        setState(() {
                                          if (widget.Searchby == 1) {
                                            Navigator.of(context, rootNavigator: true).pop(item);
                                          }
                                        });
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                        child: Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: colour.commonColor.withValues(alpha: 0.08),
                                                shape: BoxShape.circle,
                                              ),
                                              child: steps == null || offPath
                                                  ? const Icon(Icons.list_alt_rounded, color: colour.commonColor, size: 20)
                                                  : SizedBox(
                                                      width: 20, height: 20,
                                                      child: Center(
                                                        child: step?.state == JobStepState.done
                                                            ? const Icon(Icons.check_rounded, color: Color(0xFF16A34A), size: 20)
                                                            : Text('${step?.step ?? ''}',
                                                                style: AppTypography.bodySmall(color: colour.commonColor)
                                                                    .copyWith(fontWeight: FontWeight.w800)),
                                                      ),
                                                    ),
                                            ),
                                            const SizedBox(width: 16),
                                            Expanded(
                                              child: Text(
                                                item.StatusName.toString(),
                                                style: AppTypography.heading2(
                                                    color: step?.state == JobStepState.done ? Colors.grey.shade500 : const Color(0xFF1A2E5A)),
                                              ),
                                            ),
                                            if (offPath)
                                              Text('not a step', style: AppTypography.bodySmall(color: Colors.grey.shade500))
                                            else if (step?.state == JobStepState.now)
                                              const _StepTag(text: 'Now', background: Color(0xFF2563EB), foreground: Colors.white)
                                            else if (step?.state == JobStepState.next)
                                              const _StepTag(text: 'Next', background: Color(0xFFD1FAE5), foreground: Color(0xFF065F46))
                                            else
                                              Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400, size: 24),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

/// "Now" / "Next" at the end of a status row.
class _StepTag extends StatelessWidget {
  const _StepTag({required this.text, required this.background, required this.foreground});

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: AppTypography.bodySmall(color: foreground).copyWith(fontWeight: FontWeight.w800)),
    );
  }
}
