part of 'splash_cubit.dart';

final class SplashState extends Equatable {
  const SplashState({
    this.status = PageStatus.initial,
    this.launchedCount = 0,
    this.isPremium,
    this.hasCheckedPremium = false,
    this.isLoggedIn = false,
  });

  final PageStatus status;
  final int launchedCount;
  final bool? isPremium;
  final bool hasCheckedPremium;
  final bool isLoggedIn;

  @override
  List<Object?> get props => [
    status,
    launchedCount,
    isPremium,
    hasCheckedPremium,
    isLoggedIn,
  ];

  SplashState copyWith({
    PageStatus? status,
    int? launchedCount,
    bool? isPremium,
    bool? hasCheckedPremium,
    bool? isLoggedIn,
  }) {
    return SplashState(
      status: status ?? this.status,
      launchedCount: launchedCount ?? this.launchedCount,
      isPremium: isPremium ?? this.isPremium,
      hasCheckedPremium: hasCheckedPremium ?? this.hasCheckedPremium,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
    );
  }
}
