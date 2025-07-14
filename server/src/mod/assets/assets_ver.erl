%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 资产版本转换
%%% @end
%%% Created : 25 Aug 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(assets_ver).
-export([
         do/1
         ]).

-include("common.hrl").
-include("assets.hrl").

do({assets, 2,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal}) ->
    EliteCoin = 0,
    NAssets = {assets, 3,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin
    },
    do(NAssets);
do({assets, 3,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin}) ->
    HolyEqmCoin = 0,
    NAssets = {assets, 4,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin
    },
    do(NAssets);
do({assets, 4,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin}) ->
    SkinDebris = 0,
    NAssets = {assets, 5,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris
    },
    do(NAssets);
do({assets, 5,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris}) ->
    ClusterCoin = 0,
    NAssets = {assets, 6,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin
    },
    do(NAssets);
do({assets, 6,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin}) ->
    HomeCoin = 0,
    NAssets = {assets, 7,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
        HomeCoin
    },
    do(NAssets);
do({assets, 7,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
    HomeCoin}) ->
    HallowRefine = 0,
    NAssets = {assets, 8,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
        HomeCoin, HallowRefine
    },
    do(NAssets);
do({assets, 8,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
    HomeCoin, HallowRefine}) ->
    ClusterGuessCent = 0,
    NAssets = {assets, 9,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
        HomeCoin, HallowRefine, ClusterGuessCent
    },
    do(NAssets);
do({assets, 9,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
    HomeCoin, HallowRefine, ClusterGuessCent}) ->
    FeatherExchange = 0,
    NAssets = {assets, 10,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
        HomeCoin, HallowRefine, ClusterGuessCent, FeatherExchange
    },
    do(NAssets);
do({assets, 10,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
    HomeCoin, HallowRefine, ClusterGuessCent, FeatherExchange}) ->
    BraveSymbol = 0,
    NAssets = {assets, 11,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
        HomeCoin, HallowRefine, ClusterGuessCent, FeatherExchange, BraveSymbol
    },
    do(NAssets);
do({assets, 11,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
    HomeCoin, HallowRefine, ClusterGuessCent, FeatherExchange, BraveSymbol}) ->
    PeakGuessCent = 0,
    NAssets = {assets, 12,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
        HomeCoin, HallowRefine, ClusterGuessCent, FeatherExchange, BraveSymbol, PeakGuessCent
    },
    do(NAssets);
do({assets, 12,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
    HomeCoin, HallowRefine, ClusterGuessCent, FeatherExchange, BraveSymbol, PeakGuessCent}) ->
    HeroSoulCoin = 0,
    NAssets = {assets, 13,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
        HomeCoin, HallowRefine, ClusterGuessCent, FeatherExchange, BraveSymbol, PeakGuessCent, HeroSoulCoin
    },
    do(NAssets);
do({assets, Ver = 13,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
    HomeCoin, HallowRefine, ClusterGuessCent, FeatherExchange, BraveSymbol, PeakGuessCent, HeroSoulCoin}) ->
    AccRecruitHero = RecruitHero,
    NAssets = {assets, Ver + 1,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
        HomeCoin, HallowRefine, ClusterGuessCent, FeatherExchange, BraveSymbol, PeakGuessCent, HeroSoulCoin, AccRecruitHero
    },
    do(NAssets);
do({assets, Ver = 14,
    Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
    Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
    StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
    HomeCoin, HallowRefine, ClusterGuessCent, FeatherExchange, BraveSymbol, PeakGuessCent, HeroSoulCoin, AccRecruitHero}) ->
    PredictPoint = 0,
    NAssets = {assets, Ver + 1,
        Exp, Coin, SliverCoin, Gold, RedGold, GoldAcc, VipExp, Energy, EnergyMax, EnergyTime,
        Activity, Guild, ArenaCent, HeroSoul, FeatPoint, TripleRebate, FriendPoint, BossPoint,
        StarHun, StarPoint, ArenaGuessCent, SkyCoin, HeroExp, RecruitHero, RecruitHighHero, ExpeditionMedal, EliteCoin, HolyEqmCoin, SkinDebris, ClusterCoin,
        HomeCoin, HallowRefine, ClusterGuessCent, FeatherExchange, BraveSymbol, PeakGuessCent, HeroSoulCoin, AccRecruitHero, PredictPoint
    },
    do(NAssets);
do(Assets = #assets{ver = ?assets_ver}) ->
    {ok, Assets};
do(Assets) ->
    ?ERR("未知的旧数据:~w", [Assets]),
    {ok, Assets}.
