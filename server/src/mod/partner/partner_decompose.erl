%%----------------------------------------------------
%% 英雄分解
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_decompose).
-export([
    partner_decompose_info/4
    ,partner_decompose_info/5
    ,partner_decompose/2
    ,partner_return/2
    ,partner_skin_return/2

    ,partner_rollback_info/2
    ,partner_rollback/2
]).
-export([
    do_return/5
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("log.hrl").
-include("formation.hrl").
-include("gain.hrl").
-include("item.hrl").
-include("assets.hrl").
-include("trigger.hrl").
-include("holiday.hrl").

%% @doc 误分解返还
-spec do_return(#role{}, pos_integer(), pos_integer(), pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
do_return(Role = #role{item_next_id = NextId, partner_bag = PartnersBag}, Bid, Star, BreakLev, Lev) ->
    LevList = partner_data:get_lev_get_item(Lev),
    BaseData = #partner_base_data{type = Type, break_id = BreakId} = partner_data:get_base(Bid),
    BreakList = partner_data:get_break_get_item({Type, BreakId, BreakLev}),
    StarList = partner_data:get_star_get_item1(Star) ++ get_dec_items_by_star(#partner{bid = Bid, star = Star}),

    AllList = item_lib:merge(LevList ++ BreakList ++ StarList, []),
    Loss = format:val_to_loss(AllList, partner_decompose_do_return),
    case role_gain:do_notice(Role, Loss) of
        {ok, NRole} ->
            log:log_gain(Loss, Role, NRole, ?log_partner_decompose, util:fbin("英雄误分解返还扣除:~w", [{Bid, Star, BreakLev, Lev}])),
            NewPartnerT = #partner{} = partner:init_partner(NRole, BaseData, NextId, Lev, Star),
            NewPartner = partner_lib:calc_attr(NRole, NewPartnerT#partner{break_lev = BreakLev}),
            NewPartnerList = [NewPartner | PartnersBag#partner_bag.partner_list],
            NewPB = PartnersBag#partner_bag{partner_list = NewPartnerList},
            NewRole = NRole#role{partner_bag = NewPB, item_next_id = NextId + 1},
            partner:push_new_partner(NewRole, [NewPartner]),
            ?INFO("[~ts]误分解返还英雄,扣除总材料:~w, 返还英雄信息:~w", [Role#role.name, AllList, {Bid, Star, BreakLev, Lev}]),
            {ok, NewRole};
        _ ->
            ?INFO("[~ts]误分解返还英雄扣除操作失败,扣除总材料:~w, 返还英雄信息:~w", [Role#role.name, AllList, {Bid, Star, BreakLev, Lev}]),
            {false, ?T("操作失败，扣除分解材料错误")}
    end.

%% @doc 英雄分解
-spec partner_decompose(#role{}, list()) -> {ok, #role{}, pos_integer()} | {false, binary()}.
partner_decompose(Role = #role{name = Name, id = RoleId, partner_bag = PB = #partner_bag{partner_list = List}}, Ids) ->
    case length(Ids) == length(lists:usort(Ids)) of
        false ->
            ?ERR("[~ts] ~w玩家发包分解数据，直接封号处理", [Name, RoleId]),
            {false, ?T("分解失败")};
        _ ->
            case partner:check_formation_id(Role, Ids) of
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    %% 增加判断星级大于等于7不能被分解（去掉）
%%            L1 = [partner_lib:get_partner(Role, T)|| T <- Ids],
%%            case [Star || #partner{star = Star} <- L1, Star >= 7] of
%%                [] ->
                    case partner:is_lock(Role, Ids, [?partner_lock_type_1, ?partner_lock_type_2]) of
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            case partner_decompose_info(Role, Ids, [], [], partner_decompose) of
                                {ok, AddList, AddItems} ->
                                    Gain = format:val_to_gain(AddList ++ AddItems, partner_decompose),
                                    case role_gain:do_mail_and_notice(Role, Gain, ?T("英雄分解返还补发"), ?T("尊敬的玩家，您在分解英雄时背包已满。请收下本次返还奖励"), ?mail_partner_decompose, #gain_loss_opts{need_notify_fail_item = true}) of
                                        {ok, NRole, _} ->
                                            Fun = fun(PTemp = #partner{id = Id, star = Star, bid = Bid, lev = Lev, break_lev = BreakLev}, {StarL, BidL}) ->
                                                case lists:member(Id, Ids) of
                                                    true ->
                                                        log:save(partner, {NRole, PTemp, [], ?T("分解"), util:fbin("id:~w", [Id])}),
                                                        {[Star|StarL], [{Bid, Lev, Star, BreakLev}|BidL]};
                                                    _ -> {StarL, BidL}
                                                end
                                                  end,
                                            {DecStarL, DecBidL} = lists:foldl(Fun, {[], []}, List),
                                            log:log_gain(Gain, Role, NRole, ?log_partner_decompose, util:fbin("英雄分解:id:~w; bid:~w", [Ids, DecBidL])),
                                            NewList = [P ||P = #partner{id = Id} <- List, lists:member(Id, Ids) == false],
                                            NewRole0 = NRole#role{partner_bag = PB#partner_bag{partner_list = NewList}},
                                            NewRole1 = cystal_resonate:fire(NewRole0),
                                            NewRole = role_trigger:fire(#evt_partner_decompose{count = length(Ids), star = DecStarL}, NewRole1),
                                            {ok, NewRole};
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg}
                                    end;
                                {false, Msg} ->
                                    {false, Msg};
                                _ ->
                                    {false, ?T("需要重生后才能遣散")}
                            end
                    end
%%                _ ->
%%                    {false, ?T("操作失败, 存在7星或以上英雄")}
%%            end
            end
    end.

%% @doc 获取英雄分解返还的材料
-spec partner_decompose_info(#role{}, list(), list(), list()) -> {ok, list(), list()} | {false, binary()}.
partner_decompose_info(Role, Ids, L1, L2) ->
    partner_decompose_info(Role, Ids, L1, L2, other).
partner_decompose_info(_Role, [], L1, L2, _Flag) -> {ok, item_lib:merge(L1, []), L2};
partner_decompose_info(Role, [Id | Ids], L1, L2, Flag) ->
    case partner_decompose_info2(Role, Id, Flag) of
        {false, Msg} ->
            {false, Msg};
        {List, AddItems} ->
            partner_decompose_info(Role, Ids, List ++ L1, AddItems ++ L2, Flag)
    end.
partner_decompose_info2(Role, Id, Flag) ->
    case partner_lib:get_partner(Role, Id) of
        #partner{end_time = EndTime} when EndTime =/= 0 ->
            {false, ?T("赋能英雄不可使用")};
        P = #partner{eqm = EqmsT, artifacts = Artifacts, star = Star, holy_eqm = HolyEqm} ->
            {ok, List} = check_partner_rebirth_add(P),
            Artifact = [Data||{_, Data}<- Artifacts],
            Others =
            case Flag of
                partner_decompose ->
                    partner_data:get_star_get_item1(Star) ++ get_dec_items_by_star(P);
                partner_rebirth ->
                    partner_data:get_rebirth_get_item2(Star) ++ get_dec_items_by_star(P);
                _ -> []
            end,
            PartnerSkillAtem = partner_skill:get_de_compose_info(P, Flag),
            Eqms = [{BId, 1}|| #item{base_id = BId} <- EqmsT],
            {Eqms ++ List ++ Others ++ PartnerSkillAtem, Artifact ++ HolyEqm};
        _ ->
            {false, ?T("存在未知的英雄")}
    end.

check_partner_rebirth_add(P) ->
    check_partner_rebirth_add([lev, break], P, []).
check_partner_rebirth_add([], _P, L) ->
    {ok, item_lib:merge([{ItemId, ItemNum} || {ItemId, ItemNum} <- L, ItemNum > 0], [])};
check_partner_rebirth_add([lev | Other], P = #partner{lev = Lev}, L) ->
    List = partner_data:get_lev_get_item(Lev),
    check_partner_rebirth_add(Other, P, List ++ L);
check_partner_rebirth_add([break | Other], P = #partner{bid = Bid, break_lev = BreakLev, type = Type}, L) ->
    #partner_base_data{break_id = BreakId} = partner_data:get_base(Bid),
    List = partner_data:get_break_get_item({Type, BreakId, BreakLev}),
    check_partner_rebirth_add(Other, P, List ++ L).
get_dec_items_by_star(#partner{bid = Bid, star = Star}) ->
    #partner_base_data{init_star = InitStar} = partner_data:get_base(Bid),
    case partner_data:get_base(Bid) of
        #partner_base_data{init_star = InitStar} when InitStar > Star ->
            get_dec_items_by_star(Bid, InitStar, Star, []);
        _ ->
            []
    end.

get_dec_items_by_star(_Bid, Star, Star, L) -> L;
get_dec_items_by_star(Bid, InitStar, Star, L) ->
    Expend1 = partner_data:get_star_other_expend({Bid, InitStar + 1}),
    get_dec_items_by_star(Bid, InitStar + 1, Star, L ++ Expend1).

%% 英雄回退
-spec partner_return(#role{}, pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
partner_return(Role, PartnerId) ->
    case holiday_lib:get_open_holiday(Role, ?hd_93030_partner_rebirth) of
        #holiday{} ->
            case partner_lib:get_partner(Role, PartnerId) of
                #partner{bid = PBid, star = Star} ->
                    case lists:member({PBid, Star}, partner_data:get_constant(reborn_condition)) of
                        true ->
                            case partner:check_formation_id(Role, [PartnerId]) of
                                {false, Msg} ->
                                    {false, Msg};
                                _ ->
                                    case partner:is_lock(Role, [PartnerId], [?partner_lock_type_1, ?partner_lock_type_2]) of
                                        {false, Msg} ->
                                            {false, Msg};
                                        _ ->
                                            case partner_decompose_info(Role, [PartnerId], [], [], partner_rebirth) of
                                                {ok, AddList, AddItems} ->
                                                    Loss = format:val_to_loss(partner_data:get_constant(reborn_cost), partner_decompose),
                                                    Gain = format:val_to_gain(AddList ++ AddItems, partner_decompose),
                                                    GL = Loss ++ Gain,
                                                    case role_gain:do_notice(Role, GL) of
                                                        {ok, NRole = #role{partner_bag = PB = #partner_bag{partner_list = List}}} ->
                                                            log:log_gain(GL, Role, NRole, ?LS("运营活动_英雄重生"), util:fbin("英雄重生:id:~w; bid:~w; star:~w", [PartnerId, PBid, Star])),
                                                            NewList = lists:keydelete(PartnerId, #partner.id, List),
                                                            NewRole = NRole#role{partner_bag = PB#partner_bag{partner_list = NewList}},
                                                            NewRole1 = cystal_resonate:fire(NewRole),
                                                            sys_conn:pack_send(11006, {[PartnerId]}),
                                                            {ok, NewRole1};
                                                        {false, #gain{msg = Msg}} ->
                                                            {false, Msg};
                                                        {false, #loss{msg = Msg}} ->
                                                            {false, Msg}
                                                    end;
                                                {false, Msg} ->
                                                    {false, Msg};
                                                _ ->
                                                    {false, ?T("暂时无法重生，请稍后重试")}
                                            end
                                    end
                            end;
                        _ ->
                            {false, ?T("非指定英雄不可重生")}
                    end;
                _ ->
                    {false, ?T("英雄不存在")}
            end;
        _ ->
            {false, ?T("活动尚未开启")}
    end.

%% 英雄皮肤回退
-spec partner_skin_return(#role{}, list()) -> {false, bitstring()} | {ok, #role{}}.
partner_skin_return(Role, SkinIds) ->
    case holiday_lib:get_open_holiday(Role, ?hd_93030_partner_rebirth) of
        #holiday{} ->
            partner_skin_return(Role, SkinIds, []);
        _ ->
            {false, ?T("活动尚未开启")}
    end.
partner_skin_return(_Role, [], []) -> {false, ?T("没有可重生的皮肤")};
partner_skin_return(Role, [], GL) ->
    case role_gain:do_notice(Role, GL) of
        {ok, NRole} ->
            log:log_gain(GL, Role, NRole, ?LS("运营活动_英雄皮肤重生"), util:fbin("运营活动_英雄皮肤重生:~w", [GL])),
            {ok, NRole};
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        _ ->
            {false, ?T("皮肤重生失败")}
    end;
partner_skin_return(Role = #role{p_bag = Bag}, [SkinId | SkinIds], L) ->
    case lists:keyfind(SkinId, 1, partner_data:get_constant(reborn_skin_id)) of
        {SkinId, ItemId} ->
            HasSkin = case partner_skin:get_skin(Role, SkinId) of
                          #partner_skin{end_time = EndTime} when EndTime == 0 -> true;
                          _ -> false
                      end,
            HasItem = case package:count(by_base_id, ItemId, Bag) of
                          {_, HasNum} when HasNum > 0 -> HasNum;
                          _ -> 0
                      end,
            RewardNum = HasItem + util:if_true(HasSkin, 1, 0),
            case RewardNum > 0 of
                true ->
                    Loss = format:val_to_loss(util:if_true(HasItem == 0, [], [{ItemId, HasItem}]), partner_skin_return),
                    Gian = format:val_to_gain([{partner_data:get_constant(reborn_skin_reward), RewardNum}], partner_skin_return),
                    GL = Loss,
                    case role_gain:do_notice(Role, GL) of
                        {ok, NRole} ->
                            log:log_gain(GL, Role, NRole, ?LS("运营活动_英雄皮肤重生"), util:fbin("是否有皮肤:~w; 皮肤道具数量:~w; 返回物品数量:~w", [HasSkin, HasItem, RewardNum])),
                            case HasSkin of
                                true ->
                                    {ok ,NewRole} = partner_skin:del_skin(NRole, SkinId),
                                    partner_skin_return(NewRole, SkinIds, L ++ Gian);
                                _ ->
                                    partner_skin_return(NRole, SkinIds, L ++ Gian)
                            end;
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        _ ->
                            partner_skin_return(Role, SkinIds, L ++ Gian)
                    end;
                _ ->
                    partner_skin_return(Role, SkinIds, L)
            end;
        _ ->
            {false, ?T("参数错误, 存在无法回退的皮肤id")}
    end.

%% @doc 英雄回退材料计算
partner_rollback_info(Role, PartnerId) when is_integer(PartnerId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        P = #partner{star = Star, end_time = 0} ->
            case lists:member(Star, partner_data:get_rollback_star_list()) of
                true ->
                    case partner_rollback_info(P) of
                        {false, Msg} ->
                            {false, Msg};
                        {ok, AddList, NewP} ->
                            {ok,  to_rollback_award(AddList, NewP)}
                    end;
                _ -> {false, ?T("当前星级不能回退")}
            end;
        #partner{} -> {false, ?T("赋能英雄无法回退")};
        _ -> {false, ?T("英雄不存在")}
    end.
partner_rollback_info(P = #partner{lev = OldLev, star = Star, dower_skill = DowerSkills, bid = Bid, type = Type, camp_type = CampType, break_lev = OldBreakLev, end_time = 0}) ->
    RollbackStar = partner_data:get_constant(return_star),
    RollbackLev = partner_data:get_constant(return_lv),
    RollbackBreakLev = partner_data:get_constant(return_stage),
    RollbackRio = partner_data:get_constant(return_rate),

    NewStar = RollbackStar,
    NewLev = min(RollbackLev, OldLev),
    NewBreakLev = min(OldBreakLev, RollbackBreakLev),

    StarAward = rollback_award(star, {Star, CampType, Bid}),
    LevAward = rollback_award(lev, {OldLev, NewLev, RollbackRio}),
    BreakAward = rollback_award(break_lev, {OldBreakLev, NewBreakLev, Bid, Type, RollbackRio}),
    PartnerSkillAtem = partner_skill:get_de_compose_info(P, partner_rollback),

    Award1 = item_lib:merge(BreakAward, LevAward),
    Award2 = item_lib:merge(Award1, PartnerSkillAtem),
    Award = item_lib:merge(lists:reverse(StarAward), Award2),
    NewP = P#partner{lev = NewLev, star = NewStar, break_lev = NewBreakLev, dower_skill = [{Pos, SkillIdT} || {Pos, SkillIdT}<- DowerSkills, Pos =/= 2 andalso Pos =/= 3]},
    {ok, Award, NewP};
partner_rollback_info(_P) ->
    {false, ?T("赋能英雄不可使用")}.

rollback_award(star, {Star, CampType, Bid}) ->
    case partner_data:get_rollback_info({Star, CampType}) of
        {Num, Award} when Num > 0 ->
            PartnerItemId = partner_data:get_partner_item_id(Bid),
            [{PartnerItemId, Num} | Award];
        _ ->
            ?ERR("找不到数据：~w", [{Star, CampType}]),
            []
    end;

rollback_award(break_lev, {Lev, Lev, _Bid, _Type, _RollbackRio}) -> [];
rollback_award(break_lev, {OldLev, NewLev, Bid, Type, RollbackRio}) ->
    #partner_base_data{break_id = BreakId} = partner_data:get_base(Bid),
    List = partner_data:get_break_get_item({Type, BreakId, OldLev}),
    List2 = partner_data:get_break_get_item({Type, BreakId, NewLev}),
    [{Id, util:ceil((Num - list_util:keyfind(Id, List2, 0)) * RollbackRio/1000)} || {Id, Num} <- List];

rollback_award(lev, {Lev, Lev, _RollbackRio}) -> [];
rollback_award(lev, {OldLev, NewLev, RollbackRio}) ->
    List = partner_data:get_lev_get_item(OldLev),
    List2 = partner_data:get_lev_get_item(NewLev),
    [{Id,  util:ceil((Num - list_util:keyfind(Id, List2, 0)) * RollbackRio/1000)} || {Id, Num} <- List].

% 转换为客户端数据
to_rollback_award(AddList, #partner{bid = PartnerBid, star = Star, lev = Lev}) ->
    CliAddList = [{?false, ItemId, ItemNum, 0, 0} || {ItemId, ItemNum} <- AddList],
    [{?true, PartnerBid, 1, Star, Lev} | CliAddList].

%% 英雄回退
-spec partner_rollback(#role{}, pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
partner_rollback(Role, PartnerId) ->
    case check_partner_rollback(Role, PartnerId, [id, formation, lock], #{}) of
        {false, Msg} ->
            {false, Msg};
        {ok, P = #partner{star = Star, bid = PBid, lev = Lev, break_lev = BreakLev}} ->
            case partner_rollback_info(P) of
                {ok, AddList, NewP} ->
                    Loss = format:val_to_loss(partner_data:get_constant(return_cost), partner_rollback),
                    Gain = format:val_to_gain(AddList, partner_rollback),
                    case role_gain:do(Role, Gain ++ Loss) of
                        {ok, NRole = #role{partner_bag = PB = #partner_bag{partner_list = List}}} ->
                            log:log_gain(Gain ++ Loss, Role, NRole, ?LS("英雄回退"), util:fbin("英雄回退:id:~w;bid:~w;star:~w,lev:~w,break:~w,award:~w", [PartnerId, PBid, Star, Lev, BreakLev, AddList])),
                            NewP2 = partner_lib:calc_attr(NRole, NewP),
                            Newlist = lists:keystore(PartnerId, #partner.id, List, NewP2),
                            NewPB = PB#partner_bag{partner_list = Newlist},
                            NewRole0 = NRole#role{partner_bag = NewPB},
                            partner:push_ref_partner(NewRole0, NewP2),
                            NewRole1T = partner_lib:ref_formation_attr(NewRole0, PartnerId),
                            NewRole = resonate_lib:do_fire_calc(NewRole1T, PartnerId),
                            L = partner_skill:info(NewRole, [PartnerId]),
                            NewRole1 = cystal_resonate:fire(NewRole),
                            sys_conn:pack_send(11099, {L}),
                            log:save(partner, {NewRole1, P, NewP2, ?T("回退"), util:fbin("回退奖励:~w", [AddList])}),
                            {ok, to_rollback_award(AddList, NewP2), NewRole1};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {false, ?T("暂时无法重生，请稍后重试")}
            end
    end.
check_partner_rollback(_Role, _PartnerId, [], #{partner := P}) -> {ok, P};
check_partner_rollback(Role, PartnerId, [id | Other], Arge) ->
    case partner_lib:get_partner(Role, PartnerId) of
        P = #partner{star = Star, end_time = 0} ->
            case lists:member(Star, partner_data:get_rollback_star_list()) of
                true -> check_partner_rollback(Role, PartnerId, Other, Arge#{partner => P});
                _ -> {false, ?T("当前星级不能回退")}
            end;
        #partner{} -> {false, ?T("赋能英雄无法回退")};
        _ -> {false, ?T("英雄不存在")}
    end;
check_partner_rollback(Role, PartnerId, [formation | Other], Arge) ->
    case partner:check_formation_id(Role, [PartnerId]) of
        {false, Msg} -> {false, Msg};
        _ -> check_partner_rollback(Role, PartnerId, Other, Arge)
    end;
check_partner_rollback(Role, PartnerId, [lock | Other], Arge) ->
    case partner:is_lock(Role, [PartnerId], [?partner_lock_type_1, ?partner_lock_type_2]) of
        {false, Msg} -> {false, Msg};
        _ -> check_partner_rollback(Role, PartnerId, Other, Arge)
    end;
check_partner_rollback(_Role, PartnerId, [Type | _Other], _Arge) ->
    ?ERR("回退检验流程出错~w", [{PartnerId, Type}]),
    {false, ?T("参数错误")}.