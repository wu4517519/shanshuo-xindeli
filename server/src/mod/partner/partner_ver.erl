%%----------------------------------------------------
%% 英雄版本转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_ver).
-export([
    do/1
    ,do_partner_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").

%% @doc partner_bag 版本转换
do({partner_bag, Ver = 1, Type, Num, BuyNum, PartnerList, PartnberHad, CommentLikes, PartnerField, PartnerStarLev, MaxStar, PartnerDecomposes}) ->
    PartnerSkin = [],
    do({partner_bag, Ver + 1, Type, Num, BuyNum, PartnerList, PartnberHad, CommentLikes, PartnerField, PartnerStarLev, MaxStar, PartnerDecomposes, PartnerSkin});
do(PBag = #partner_bag{ver = ?PARTNER_BAG_VER, partner_list = PartnerList, partner_had = PartnberHad}) ->
    NewPartnerList = [do_partner_ver(P) || P <- PartnerList],
    NewPartnberHad = do_partner_had_ver(PartnberHad, NewPartnerList, []),
    {ok, PBag#partner_bag{partner_list = NewPartnerList, partner_had = NewPartnberHad, partner_decomposes = []}};
do(PBag) ->
    ?ERR("未知的旧数据:~w", [PBag]),
    {ok, PBag}.

do_partner_ver({partner, Ver = 1, Id, Bid, Type, Career, Islock, PosType, CampType, RareType, Lev, Quality, Exp, Name, Star, StarStep, StarAttr,
    BreakLev, BreakAttr, Power, BaseAttr, GroupAttr, AllAttr, Skills, BreakSkills, SetSkills, Eqm, HiddenSkills, Artifacts, Fetter, FetterAttr,
    FetterPower, ScoreLists, Gemstones, AwakenCount, AwakenSkills, AddStar}) ->
    DowerSkill = [],
    do_partner_ver({partner, Ver + 1, Id, Bid, Type, Career, Islock, PosType, CampType, RareType, Lev, Quality, Exp, Name, Star, StarStep, StarAttr,
        BreakLev, BreakAttr, Power, BaseAttr, GroupAttr, AllAttr, Skills, BreakSkills, SetSkills, Eqm, HiddenSkills, Artifacts, Fetter, FetterAttr,
        FetterPower, ScoreLists, Gemstones, AwakenCount, AwakenSkills, AddStar, DowerSkill});
do_partner_ver({partner, Ver = 2, Id, Bid, Type, Career, Islock, PosType, CampType, RareType, Lev, Quality, Exp, Name, Star, StarStep, StarAttr,
    BreakLev, BreakAttr, Power, BaseAttr, GroupAttr, AllAttr, Skills, BreakSkills, SetSkills, Eqm, HiddenSkills, Artifacts, Fetter, FetterAttr,
    FetterPower, ScoreLists, Gemstones, AwakenCount, AwakenSkills, AddStar, DowerSkill}) ->
    Jewelry = [],
    do_partner_ver({partner, Ver + 1, Id, Bid, Type, Career, Islock, PosType, CampType, RareType, Lev, Quality, Exp, Name, Star, StarStep, StarAttr,
        BreakLev, BreakAttr, Power, BaseAttr, GroupAttr, AllAttr, Skills, BreakSkills, SetSkills, Eqm, HiddenSkills, Artifacts, Fetter, FetterAttr,
        FetterPower, ScoreLists, Gemstones, AwakenCount, AwakenSkills, AddStar, DowerSkill, Jewelry});
do_partner_ver({partner, Ver = 3, Id, Bid, Type, Career, Islock, PosType, CampType, RareType, Lev, Quality, Exp, Name, Star, StarStep, StarAttr,
    BreakLev, BreakAttr, Power, BaseAttr, GroupAttr, AllAttr, Skills, BreakSkills, SetSkills, Eqm, HiddenSkills, Artifacts, Fetter, FetterAttr,
    FetterPower, ScoreLists, Gemstones, AwakenCount, AwakenSkills, AddStar, DowerSkill, Jewelry}) ->
    UseSkin = 0,
    do_partner_ver({partner, Ver + 1, Id, Bid, Type, Career, Islock, PosType, CampType, RareType, Lev, Quality, Exp, Name, Star, StarStep, StarAttr,
        BreakLev, BreakAttr, Power, BaseAttr, GroupAttr, AllAttr, Skills, BreakSkills, SetSkills, Eqm, HiddenSkills, Artifacts, Fetter, FetterAttr,
        FetterPower, ScoreLists, Gemstones, AwakenCount, AwakenSkills, AddStar, DowerSkill, Jewelry, UseSkin});
do_partner_ver({partner, Ver = 4, Id, Bid, Type, Career, Islock, PosType, CampType, RareType, Lev, Quality, Exp, Name, Star, StarStep, StarAttr,
    BreakLev, BreakAttr, Power, BaseAttr, GroupAttr, AllAttr, Skills, BreakSkills, SetSkills, Eqm, HiddenSkills, Artifacts, Fetter, FetterAttr,
    FetterPower, ScoreLists, Gemstones, AwakenCount, AwakenSkills, AddStar, DowerSkill, Jewelry, UseSkin}) ->
    EndTime = 0,
    do_partner_ver({partner, Ver + 1, Id, Bid, Type, Career, Islock, PosType, CampType, RareType, Lev, Quality, Exp, Name, Star, StarStep, StarAttr,
        BreakLev, BreakAttr, Power, BaseAttr, GroupAttr, AllAttr, Skills, BreakSkills, SetSkills, Eqm, HiddenSkills, Artifacts, Fetter, FetterAttr,
        FetterPower, ScoreLists, Gemstones, AwakenCount, AwakenSkills, AddStar, DowerSkill, Jewelry, UseSkin, EndTime});
do_partner_ver({partner, Ver = 5, Id, Bid, Type, Career, Islock, PosType, CampType, RareType, Lev, Quality, Exp, Name, Star, StarStep, StarAttr,
    BreakLev, BreakAttr, Power, BaseAttr, GroupAttr, AllAttr, Skills, BreakSkills, SetSkills, Eqm, HiddenSkills, Artifacts, Fetter, FetterAttr,
    FetterPower, ScoreLists, Gemstones, AwakenCount, AwakenSkills, AddStar, DowerSkill, Jewelry, UseSkin, EndTime}) ->
    ResonateLev = 0,
    do_partner_ver({partner, Ver + 1, Id, Bid, Type, Career, Islock, PosType, CampType, RareType, Lev, Quality, Exp, Name, Star, StarStep, StarAttr,
        BreakLev, BreakAttr, Power, BaseAttr, GroupAttr, AllAttr, Skills, BreakSkills, SetSkills, Eqm, HiddenSkills, Artifacts, Fetter, FetterAttr,
        FetterPower, ScoreLists, Gemstones, AwakenCount, AwakenSkills, AddStar, DowerSkill, Jewelry, UseSkin, EndTime, ResonateLev});
do_partner_ver({partner, Ver = 6, Id, Bid, Type, Career, Islock, PosType, CampType, RareType, Lev, Quality, Exp, Name, Star, StarStep, StarAttr,
    BreakLev, BreakAttr, Power, BaseAttr, GroupAttr, AllAttr, Skills, BreakSkills, SetSkills, Eqm, HiddenSkills, Artifacts, Fetter, FetterAttr,
    FetterPower, ScoreLists, Gemstones, AwakenCount, AwakenSkills, AddStar, DowerSkill, Jewelry, UseSkin, EndTime, ResonateLev}) ->
    ResonateBreakLev = 0,
    do_partner_ver({partner, Ver + 1, Id, Bid, Type, Career, Islock, PosType, CampType, RareType, Lev, Quality, Exp, Name, Star, StarStep, StarAttr,
        BreakLev, BreakAttr, Power, BaseAttr, GroupAttr, AllAttr, Skills, BreakSkills, SetSkills, Eqm, HiddenSkills, Artifacts, Fetter, FetterAttr,
        FetterPower, ScoreLists, Gemstones, AwakenCount, AwakenSkills, AddStar, DowerSkill, Jewelry, UseSkin, EndTime, ResonateLev, ResonateBreakLev});
do_partner_ver(P = #partner{ver = ?PARTNER_VER, is_lock = IsLock, eqm = Eqms, artifacts = Artifacts}) ->
    NewEqms = [item_ver:do(I, #{}) || I <- Eqms],
    NewArtifacts = [{Pos, item_ver:do(I, #{})} || {Pos, I}<- Artifacts],
    NewIsLock =
    case is_list(IsLock) of
        false -> [];
        _ -> IsLock
    end,
    P#partner{eqm = NewEqms, is_lock = NewIsLock, artifacts = NewArtifacts};
do_partner_ver(P) ->
    ?ERR("英雄数据版本转换失败：~w", [P]),
    P.

do_partner_had_ver([], _NewPartnerList, L) -> L;
do_partner_had_ver([{PartnerId, IsLike, Num} | PartnberHad], NewPartnerList, L) ->
    Star =
    case [StarT||#partner{bid = Bid, star = StarT} <-NewPartnerList, Bid == PartnerId] of
        [] -> 0;
        Temp -> lists:max(Temp)
    end,
    NewL =
    case lists:keyfind(PartnerId, 1, L) of
        {PartnerId, 0, 0, OldStar} when Star =< OldStar -> L;
        _ -> lists:keystore(PartnerId, 1, L, {PartnerId, 0, 0, Star})
    end,
    do_partner_had_ver(PartnberHad, NewPartnerList, NewL);
do_partner_had_ver([{PartnerId, IsLike, Num, Star}|PartnberHad], NewPartnerList, L) ->
    NewL =
        case lists:keyfind(PartnerId, 1, L) of
            {PartnerId, 0, 0, OldStar} when Star =< OldStar -> L;
            _ -> lists:keystore(PartnerId, 1, L, {PartnerId, IsLike, Num, Star})
        end,
    do_partner_had_ver(PartnberHad, NewPartnerList, NewL).

