import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:maleva/core/theme/palette.dart';
import 'package:maleva/core/utils/app_globals.dart';

class CustomGradientAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool isTablet;
  final List<Widget>? actions;
  final bool showBackButton;

  const CustomGradientAppBar({
    super.key,
    required this.title,
    this.isTablet = false,
    this.actions,
    this.showBackButton = false,
  });

  @override
  Widget build(BuildContext context) {
    // Fetch the logged-in username securely
    final String userName = AppGlobals.storagenew.getString('Username') ?? '';

    return AppBar(
      automaticallyImplyLeading: false,
      elevation: 0,
      toolbarHeight: isTablet ? 68 : 62,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Palette.blue700, Palette.blue400],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      ),
      leading: Builder(
        builder: (context) {
          final scaffold = Scaffold.maybeOf(context);
          final hasDrawer = scaffold?.hasDrawer ?? false;

          if (showBackButton) {
            return IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              color: Colors.white,
              onPressed: () => Navigator.pop(context),
            );
          } else if (hasDrawer) {
            return IconButton(
              icon: const Icon(Icons.menu_rounded, size: 26),
              color: Colors.white,
              onPressed: () => scaffold!.openDrawer(),
            );
          }
          return const SizedBox.shrink(); // No leading widget needed
        },
      ),
      title: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.lato(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: isTablet ? 19 : 17,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            userName,
            style: GoogleFonts.lato(
              color: Colors.white.withValues(alpha: 0.65),
              fontWeight: FontWeight.w500,
              fontSize: isTablet ? 13 : 12,
            ),
          ),
        ],
      ),
      actions: [
        // The action icons may be wider than the phone (the CS home has 9): they scroll sideways inside the room
        // left after the menu / back button, so they never slide over it (RenderFlex overflow, 2026-12-04).
        if (actions != null && actions!.isNotEmpty)
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: (MediaQuery.sizeOf(context).width - kToolbarHeight - (showBackButton ? 48 : 0) - 4)
                  .clamp(48.0, double.infinity),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(mainAxisSize: MainAxisSize.min, children: actions!),
            ),
          ),
        Builder(
          builder: (context) {
            final scaffold = Scaffold.maybeOf(context);
            final hasDrawer = scaffold?.hasDrawer ?? false;
            
            // If the back button is occupying the leading slot, put the menu icon on the right.
            if (showBackButton && hasDrawer) {
              return IconButton(
                icon: const Icon(Icons.menu_rounded, size: 26),
                color: Colors.white,
                onPressed: () => scaffold!.openDrawer(),
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ],
      iconTheme: const IconThemeData(color: Colors.white),
    );
  }

  @override
  Size get preferredSize => Size.fromHeight(isTablet ? 68 : 62);
}
