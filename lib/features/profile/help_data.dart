import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Help center content (Figma H1–H4). Titles come from the Figma FAQ
/// instances; answers are short mock copy (English keys, translated via
/// dict_profile.dart).
class HelpTopic {
  const HelpTopic(this.title, this.icon, this.tone, this.articles, {this.common = 6});
  final String title;
  final IconData icon;

  /// 0 green · 1 red · 2 amber · 3 blue · 4 violet · 5 neutral.
  final int tone;

  /// (question, answer)
  final List<(String, String)> articles;

  /// How many show under COMMON QUESTIONS on H3.
  final int common;

  Color get fg => switch (tone) {
        0 => AppColors.success,
        1 => AppColors.actionPrimary,
        2 => AppColors.warning,
        3 => AppColors.info,
        4 => AppColors.violet,
        _ => AppColors.textPrimary,
      };
  Color get bg => switch (tone) {
        0 => AppColors.successBg,
        1 => AppColors.actionPrimarySubtle,
        2 => AppColors.warningBg,
        3 => AppColors.infoBg,
        4 => AppColors.violetBg,
        _ => AppColors.bgMuted,
      };
}

const helpTopics = <HelpTopic>[
  HelpTopic('Payouts & cash', Icons.account_balance_wallet_outlined, 0, [
    ('When do weekly payouts arrive?',
        'Weekly payouts are sent every Tuesday for the previous Mon–Sun. Most banks show the money the same day; some take up to 1 business day.'),
    ('How instant cash-out works',
        'Go to Earnings › Wallet › Cash out now. The money is sent to your payout account within minutes for a \$0.50 fee.'),
    ('Settling cash you collected',
        'Cash from cash-on-delivery orders belongs to Red Ant. Settle it with KHQR, let us deduct it from your next payout, or pay at a Red Ant hub.'),
    ('Changing your payout bank',
        'Go to Earnings › Wallet › Payout methods and add the new account. Payouts go to the account marked as default.'),
    ('Why is my payout lower than expected?',
        'Cash you collected and haven’t settled is deducted from your payout. Open the payout to see each deduction.'),
    ('Downloading statements & receipts',
        'Open any payout in Payout history to download its receipt, or download a weekly or monthly report from Earnings.'),
    ('Payout failed or returned',
        'This usually means the account number or name doesn’t match your bank. Check your payout method; we retry the next day.'),
    ('Adding a Wing or TrueMoney wallet',
        'Mobile wallets are coming soon. For now, payouts go to ABA, ACLEDA, Canadia or Prince Bank accounts.'),
    ('Cash-out limits', 'You can cash out up to 3 times a day and up to \$200 a day. The minimum cash-out is \$5.'),
    ('Income records for tax',
        'Monthly reports in Earnings list every payout, fee and bonus. Keep them for your records or share them with your accountant.'),
    ('How tips are paid', 'Online tips are added to your earnings in full. Cash tips are yours to keep and are not settled with Red Ant.'),
    ('USD and KHR amounts',
        'Earnings are shown in USD with an approximate riel amount. Customers can pay cash in USD or KHR at the rate shown in the order.'),
  ]),
  HelpTopic('Orders & delivery', Icons.inventory_2_outlined, 1, [
    ('Accepting and declining orders',
        'Tap Accept order before the timer ends. Declining is fine, but many declines lower your acceptance rate and priority.'),
    ('What to do at pickup',
        'Show the order code at the counter, check every item against the list in the app and swipe Picked up when you leave.'),
    ('Customer not available',
        'Call and message the customer, then wait 5 minutes at the drop-off. If there is still no answer, tap Customer not available and follow the steps.'),
    ('Proof of delivery & PIN',
        'Ask the customer for their 4-digit PIN, or take a photo of the order at the door when they choose contactless delivery.'),
    ('Cancelled orders & compensation',
        'If an order is cancelled after you picked it up, you still get the delivery fee. Cancellations before pickup pay a waiting fee if you waited at the store.'),
    ('Reporting a damaged order', 'Take a photo before you hand it over and report it from the order’s ⋮ menu. Support will tell the customer.'),
    ('Multiple orders on one trip', 'When orders go the same way you may get a stacked trip. The app shows the drop-off order and pays each delivery fee.'),
    ('Order isn’t ready at the store', 'Wait times over 10 minutes are paid. Tap Report issue if the store asks you to wait much longer.'),
    ('Wrong or missing items', 'Don’t leave the store with an incomplete order. Ask the store to fix it, or report it so support can update the customer.'),
    ('Customer changed the address', 'Only accept changes made in the app — the fee updates automatically. Never agree to a new address by phone.'),
    ('Large or heavy orders', 'Orders over 10 kg are only sent to vehicles that can carry them. If an order is too big, report it before pickup.'),
    ('Delivering to a condo or office', 'Use the note and floor in the order. If security won’t let you in, call the customer to meet you at the lobby.'),
    ('Leaving the order at the door', 'Only leave an order when the customer chose contactless delivery. Take a clear photo as proof.'),
    ('Food safety and sealed bags', 'Keep bags sealed and upright in your delivery box. Never open a bag, even to check an item.'),
    ('Customer cancels at the door', 'Tap Customer cancelled and follow the steps. You keep the delivery fee; support tells you what to do with the order.'),
    ('Returning an undelivered order', 'If the app asks you to return an order, take it back to the store and swipe Returned. You are paid for the trip.'),
    ('Order limits for your vehicle', 'Bicycles and motorbikes get orders that fit a delivery box. Update your vehicle in Profile to get larger orders.'),
    ('Rating a store or customer', 'After each delivery you can rate the store and the customer. Ratings help us fix problems and are kept private.'),
  ]),
  HelpTopic('Documents', Icons.description_outlined, 2, [
    ('Documents you need to drive', 'A valid driving licence, national ID card, vehicle registration, vehicle insurance and a background check.'),
    ('Renewing your driving licence',
        'Upload the renewed licence in Profile › Documents before the old one expires. You can keep driving while we review it.'),
    ('Photo tips for uploads', 'Use good light, place the card on a dark surface and make sure all four corners and the text are sharp.'),
    ('How long reviews take', 'Most documents are reviewed in under 24 hours. We notify you as soon as the review is done.'),
    ('Why was my document rejected?', 'Usually the photo was blurry, cut off or expired. Open the document to see the reason and upload a new photo.'),
    ('Updating your vehicle', 'Go to Profile › Vehicle information › Request vehicle change and upload the new registration and insurance.'),
    ('Keeping your documents private', 'Your documents are encrypted and only seen by the Red Ant review team. Customers never see them.'),
  ], common: 7),
  HelpTopic('App & GPS', Icons.location_on_outlined, 3, [
    ('Fixing “GPS signal lost”', 'Move to an open area, turn location to High accuracy and keep the app open. Tap Retry GPS on the map.'),
    ('Battery & location settings', 'Allow location “All the time” and turn off battery saver for Red Ant Driver so orders keep arriving.'),
    ('Using turn-by-turn navigation', 'Tap Navigate on the order to open your navigation app. Change it in Profile › Navigation app.'),
    ('Going online and offline', 'Tap the ONLINE pill on Home to start or end your shift. Take a break to pause orders without ending the shift.'),
    ('Changing language and dark mode', 'Go to Profile › Language for English, ខ្មែរ or 中文, and Profile › Appearance for light or dark mode.'),
    ('App keeps logging out', 'Make sure your phone’s date and time are automatic and that you use the latest version of the app.'),
    ('Notifications not arriving', 'Allow notifications for Red Ant Driver and check Profile › Notifications. New-order alerts can’t be turned off.'),
    ('Updating the app', 'Update from the App Store or Google Play. Old versions may stop receiving orders.'),
    ('Using the app on low data', 'The app uses about 50 MB a day. Maps use the most — download offline maps in your navigation app on Wi-Fi.'),
  ], common: 9),
  HelpTopic('Bonuses & rating', Icons.card_giftcard_rounded, 4, [
    ('How streak bonuses work', 'Finish the number of trips shown in a row without declining to unlock the streak bonus.'),
    ('Peak-hour and rain bonuses', 'Peak and rain bonuses are added to every trip in the zone and time shown. The bonus is shown before you accept.'),
    ('Your rating explained', 'Your rating is the average of your last 100 rated trips. Customers rate speed, care and friendliness.'),
    ('Improving your on-time rate', 'Leave for the store as soon as you accept and update the order status at every step.'),
    ('When bonuses are paid', 'Bonuses are added to your earnings right away and paid with your next weekly payout.'),
    ('Why didn’t I get a bonus?', 'Check the bonus rules in the notification. Trips outside the zone or time, or cancelled trips, don’t count.'),
  ]),
  HelpTopic('Safety', Icons.verified_user_outlined, 5, [
    ('Riding safely in the rain', 'Slow down, keep a longer braking distance and avoid flooded streets. You can take a break at any time.'),
    ('Emergency help & SOS', 'Open Safety toolkit › Emergency SOS to call police, ambulance or fire. Your live location is shared with our safety team.'),
    ('Dealing with difficult customers', 'Stay calm and polite, don’t argue, and leave if you feel unsafe. Report what happened from the Safety toolkit.'),
    ('Reporting an accident', 'Make sure you are safe first, call 117 or 119 if needed, then report it from the Safety toolkit.'),
    ('Night delivery tips', 'Use your lights, wear reflective clothing, stay on well-lit roads and share your live trip with a trusted contact.'),
  ], common: 5),
];

/// H1 "TOP QUESTIONS" — (question, answer).
const topQuestions = <(String, String)>[
  ('When do I get paid?', 'Weekly payouts are sent every Tuesday for the previous Mon–Sun. Instant cash-out is available any time for a \$0.50 fee.'),
  ('How do I settle cash I collected?',
      'Go to Earnings › Wallet › Settle cash. Pay with KHQR, deduct it from your next payout or pay at a Red Ant hub.'),
  ('What if my licence is about to expire?',
      'Upload the renewed licence in Profile › Documents before it expires. You can keep driving while we review it.'),
  ('A customer isn’t answering — what do I do?',
      'Call and message them, then wait 5 minutes at the drop-off. Tap Customer not available and support will tell you what to do.'),
  ('How is my on-time rate calculated?', 'It’s the share of your deliveries in the last 30 days that arrived before the delivery deadline shown in the order.'),
];
