import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:sub_notifier_app/domain/repositories/subscription/subscription.dart';
import 'package:sub_notifier_app/i18n/strings.g.dart';
import 'package:sub_notifier_app/locator/di.dart';
import 'package:sub_notifier_app/services/services.dart';

part 'subscription_event.dart';
part 'subscription_state.dart';

class SubscriptionBloc extends Bloc<SubscriptionEvent, SubscriptionState> {

  final Box<SubscriptionModel> _subscriptionBox;

  SubscriptionBloc(Box box)
      : _subscriptionBox = box as Box<SubscriptionModel>,
        super(SubscriptionInitial()) {
    on<CreateSubscription>(_createSubscription);
    on<EditSubscription>(_editSubscription);
    on<LoadSubscriptions>(_loadSubscriptions);
    on<LoadSubscription>(_loadSubscription);
    on<RemoveSubscription>(_removeSubscription);
  }

  // CREATE
  Future<void> _createSubscription(event, emit) async {
    try {
      final subscription = SubscriptionModel(
        id: event.id,
        name: event.name,
        imageUrl: event.imageUrl,
        whenPay: event.whenPay,
        whenNotify: event.whenNotify,
        notes: event.notes,
      );

      await _subscriptionBox.put(event.id, subscription);

      // schedule new notification
      await NotiService().scheduleNotification(
        id: subscription.id.hashCode,
        title: t.notification.title,
        body: t.notification.body(sub: subscription.name),
        dateTime: event.whenNotify,
      );

      emit(SubscriptionsLoaded(
        subscriptions: _subscriptionBox.values.toList(),
      ));
    } catch (e) {
      emit(SubscriptionError(error: e));
    }
  }

  // EDIT
  Future<void> _editSubscription(event, emit) async {
    try {
      final newSubscription = SubscriptionModel(
        id: event.id,
        name: event.name,
        imageUrl: event.imageUrl,
        whenPay: event.whenPay,
        whenNotify: event.whenNotify,
        notes: event.notes,
      );

      // Update Hive
      await _subscriptionBox.put(event.id, newSubscription);

      // Cancel old notification
      await NotiService().cancelNotification(id: event.id.hashCode);

      // Reschedule updated notification
      await NotiService().scheduleNotification(
        id: event.id.hashCode,
        title: t.notification.title,
        body: t.notification.body(sub: newSubscription.name),
        dateTime: newSubscription.whenNotify,
      );

      emit(SubscriptionLoaded(subscription: newSubscription));
    } catch (e) {
      emit(SubscriptionError(error: e));
    }
  }

  // LOAD ALL
  Future<void> _loadSubscriptions(event, emit) async {
    try {
      emit(SubscriptionsLoaded(
        subscriptions: _subscriptionBox.values.toList(),
      ));
    } catch (e) {
      emit(SubscriptionError(error: e));
    }
  }

  // LOAD ONE
  Future<void> _loadSubscription(event, emit) async {
    try {
      final subscription = _subscriptionBox.get(event.id);

      /// prevent null crash
      if (subscription == null) {
        emit(SubscriptionError(error: "Subscription not found"));
        return;
      }

      emit(SubscriptionLoaded(subscription: subscription));
    } catch (e) {
      emit(SubscriptionError(error: e));
    }
  }

  // REMOVE
  Future<void> _removeSubscription(event, emit) async {
    try {
      await NotiService().cancelNotification(id: event.id.hashCode);
      await _subscriptionBox.delete(event.id);
      talker.info('Subscription Removed');
    } catch (e) {
      emit(SubscriptionError(error: e));
    }
  }
}
