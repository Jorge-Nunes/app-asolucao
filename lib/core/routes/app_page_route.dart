import 'package:flutter/material.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';

class AppPageRoute<T> extends PageRouteBuilder<T> {
  AppPageRoute({
    required WidgetBuilder builder,
    super.settings,
    super.fullscreenDialog,
  }) : super(
         pageBuilder:
             (context, animation, secondaryAnimation) => builder(context),
         transitionDuration: AppMotion.page,
         reverseTransitionDuration: AppMotion.fast,
         transitionsBuilder: (context, animation, secondaryAnimation, child) {
           final curved = CurvedAnimation(
             parent: animation,
             curve: AppMotion.easeOut,
             reverseCurve: AppMotion.easeInOut,
           );
           return FadeTransition(
             opacity: curved,
             child: SlideTransition(
               position: Tween<Offset>(
                 begin: const Offset(0, 0.025),
                 end: Offset.zero,
               ).animate(curved),
               child: child,
             ),
           );
         },
       );
}
