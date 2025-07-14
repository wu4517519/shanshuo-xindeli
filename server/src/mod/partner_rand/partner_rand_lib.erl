%%----------------------------------------------------
%% 英雄随机池
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_rand_lib).
-export([
    login/1
    ,get_power_type/2
    ,match/3
    ,match_self_partner/2
    ,check_push_partner/4
    ,calc_career_add_pro/1
    ,planes_match/4
]).
-export([
    gm_match/1
    ,apply_gm_mathc/3
    ,gm_match2/1
    ,apply_gm_mathc2/3
    ,to_sys_robot/2
]).
-include("common.hrl").
-include("role.hrl").
-include("partner_rand.hrl").
-include("partner.hrl").
-include("item.hrl").
-include("var.hrl").
-include("planes.hrl").
-include("formation.hrl").

%% GM命令
gm_match(Role = #role{id = RoleId, partner_bag = #partner_bag{partner_list = PartnerList},
    m_planes = #m_planes{load_partners = LoadPartners, partners_hp_radio = PartnerHpRadio}}) ->
    SortPartners = util:keys_sort([#partner.power], PartnerList),
    Top5Partners = lists:sublist(SortPartners, 5),
    MatchPower = lists:sum([Power0 || #partner{power = Power0} <- Top5Partners]) / max(1, length(Top5Partners)),
%%    CampAddPros = calc_career_add_pro(Role),
    {Top5AlivePartnerBids, ALLAlivePartnerBidPower} = filter_planes_alive_partner(PartnerList, LoadPartners, PartnerHpRadio),
    BidProRios = calc_all_add_pro(Role, MatchPower, ALLAlivePartnerBidPower),

    PosTypes = calc_match_pos_type(lists:seq(1,4), Top5AlivePartnerBids, []),
    partner_rand_match_mgr:info(RoleId, {match, self(), RoleId, MatchPower, PosTypes, BidProRios, #{group_id => 1}, {?MODULE, apply_gm_mathc, [MatchPower]}}),
    ok.
apply_gm_mathc(Role, MatchList, MatchPower) ->
    AllPosList = lists:seq(1, 4),
    MatchList2 = partner_rand_lib:match_self_partner(Role, AllPosList -- [Pos || #planes_load_partner{pos = Pos} <- MatchList]),
    MatchInfo1 = [{Pos, Bid, Power} || #planes_load_partner{pos = Pos, bid = Bid, power = Power}<- MatchList],
    MatchInfo2 = [{Pos, Bid, Power} || #planes_load_partner{pos = Pos, bid = Bid, power = Power}<- MatchList2],
    Msg = util:fbin(?T("匹配战力:~w 英雄池匹配结果:~w 自身英雄匹配结果:~w"), [MatchPower, MatchInfo1, MatchInfo2]),
    sys_conn:pack_send(10399, {?true, unicode:characters_to_binary(Msg)}),
    {ok,Role}.
%% GM命令
gm_match2(Role = #role{id = RoleId, partner_bag = #partner_bag{partner_list = PartnerList},
    m_planes = #m_planes{load_partners = LoadPartners, partners_hp_radio = PartnerHpRadio}}) ->
    SortPartners = util:keys_sort([#partner.power], PartnerList),
    Top5Partners = lists:sublist(SortPartners, 5),
    MatchPower = lists:sum([Power0 || #partner{power = Power0} <- Top5Partners]) / max(1, length(Top5Partners)),
%%    CampAddPros = calc_career_add_pro(Role),
    {Top5AlivePartnerBids, ALLAlivePartnerBidPower} = filter_planes_alive_partner(PartnerList, LoadPartners, PartnerHpRadio),
    BidProRios = calc_all_add_pro(Role, MatchPower, ALLAlivePartnerBidPower),

    PosTypes = calc_match_pos_type(lists:seq(1,4), Top5AlivePartnerBids, []),
    partner_rand_match_mgr:info(RoleId, {match, self(), RoleId, MatchPower, PosTypes, BidProRios, #{group_id => 1}, {?MODULE, apply_gm_mathc, [MatchPower]}}),
    ok.
apply_gm_mathc2(Role, MatchList, MatchPower) ->
    AllPosList = lists:seq(1, 4),
    MatchList2 = partner_rand_lib:match_self_partner(Role, AllPosList -- [Pos || #planes_load_partner{pos = Pos} <- MatchList]),
    MatchInfo1 = [{Pos, Bid, Power} || #planes_load_partner{pos = Pos, bid = Bid, power = Power}<- MatchList],
    MatchInfo2 = [{Pos, Bid, Power} || #planes_load_partner{pos = Pos, bid = Bid, power = Power}<- MatchList2],
    ?INFO("匹配战力:~w 英雄池匹配结果:~w 自身英雄匹配结果:~w", [MatchPower, MatchInfo1, MatchInfo2]),
    {ok,Role}.

%% @doc 登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{id = RoleId, partner_bag = #partner_bag{partner_list = PL}}) ->
    Now = date:unixtime(),
    LastTime = var:get_var(Role, other, ?var_other_partner_rand_push, 0),
    case var:get_var(Role, day, ?var_day_partner_rand_push, ?false) of
        ?false when Now > LastTime + 86900 ->
            ArenaRank = arena_lib:role_rank(RoleId),
            case ArenaRank > 0 andalso ArenaRank =< 100 of 
                true ->
                    #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_ARENA),
                    PIds = [PId || #formation_pos{id = PId} <- PosInfo],
                    PL1 = [P || P = #partner{id = PId} <- PL, cystal_resonate:can_employ(Role, PId) =:= true],
                    case check_push_partner(RoleId, PL1, PIds, []) of
                        PushL = [_ | _] ->
                            ?DEBUG("待上传~w个英雄", [length(PushL)]),
                            case big_world_lib:center_node() == cluster_lib:center_node() of
                                true ->
                                    cluster_lib:cast(center, c_partner_rand_mgr, info, [{push_partner, PushL}]);
                                _ ->
                                    cluster_lib:cast(center, c_partner_rand_mgr, info, [{push_partner, PushL}]),
                                    big_world_lib:cast(center, c_partner_rand_mgr, info, [{push_partner, PushL}])
                            end;
                        _ ->
                            skip
                    end,
                    Role1 = var:set_var(Role, day, ?var_day_partner_rand_push, ?true),
                    NRole = var:set_var(Role1, other, ?var_other_partner_rand_push, Now),
                    {ok, NRole};
                _ -> 
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

check_push_partner(_RoleId, [], _PIds, L) ->
    L;
check_push_partner(RoleId, [#partner{star = Star} | Partners], PIds, L) when Star < 5 ->
    check_push_partner(RoleId, Partners, PIds, L);
check_push_partner(RoleId, [#partner{lev = Lev, star = 5} | Partners], PIds, L) when Lev < 2 ->
    check_push_partner(RoleId, Partners, PIds, L);
check_push_partner(RoleId, [#partner{lev = Lev, star = Star} | Partners], PIds, L) when Lev < 100 andalso Star > 5 ->
    check_push_partner(RoleId, Partners, PIds, L);
check_push_partner(RoleId, [P = #partner{id = PId, bid = Bid, star = Star, power = Power, eqm = Eqm} | Partners], PIds, L) when length(Eqm) >= 4 ->
    case partner:max_star(Bid) >= 10 andalso lists:member(PId, PIds) of
        true ->
            {PowerType, MaxNum} = partner_rand_lib:get_power_type(Power, Star),
            Num = partner_rand_mgr:get_num({Bid, Star, PowerType}),
            case Num >= MaxNum of
                true ->
                    check_push_partner(RoleId, Partners, PIds, L);
                _ ->
                    check_push_partner(RoleId, Partners, PIds, [to_partner_rand(RoleId, P) | L])
            end;
        _ ->
            check_push_partner(RoleId, Partners, PIds, L)
    end;
check_push_partner(RoleId, [_ | Partners], PIds, L) ->
    check_push_partner(RoleId, Partners, PIds, L).

%% @doc 获取战力区间
-spec get_power_type(pos_integer(), pos_integer()) -> {pos_integer(), pos_integer()}.
get_power_type(Power, Star) ->
    AllType = planes_data:get_match_power_type(),
    case [{Type, MaxNum} || {Type, Min, Max, MaxNum, StarT} <- AllType, Power > Min andalso Power =< Max andalso StarT == Star] of
        [{TypeT, MaxNumT} | _] -> {TypeT, MaxNumT};
        _ -> {0, 0}
    end.

%% @doc 匹配操作
-spec match(#role{}, pos_integer(), tuple()) -> {pos_integer(), pos_integer()}.
match(Role = #role{id = RoleId, partner_bag = #partner_bag{partner_list = PartnerList},
    m_planes = #m_planes{load_partners = LoadPartners, partners_hp_radio = PartnerHpRadio}}, {M, F, A}, Args) ->
    SortPartners = util:keys_sort([#partner.power], PartnerList),
    Top5Partners = lists:sublist(SortPartners, 5),
    MatchPower = lists:sum([Power0 || #partner{power = Power0} <- Top5Partners]) / max(1, length(Top5Partners)),
%%    CampAddPros = calc_career_add_pro(Role),
    {Top5AlivePartnerBids, ALLAlivePartnerBidPower} = filter_planes_alive_partner(PartnerList, LoadPartners, PartnerHpRadio),
    BidProRios = calc_all_add_pro(Role, MatchPower, ALLAlivePartnerBidPower),

    PosTypes = calc_match_pos_type(lists:seq(1,4), Top5AlivePartnerBids, []),

    partner_rand_match_mgr:info(RoleId, {match, self(), RoleId, MatchPower, PosTypes, BidProRios, Args, {M, F, A}}),
    ok.
calc_match_pos_type([], _Top5AlivePartnerBids, L) -> L;
calc_match_pos_type([Pos | Other], Top5AlivePartnerBids, L) ->
    Groups = get_planes_groups(Pos, Top5AlivePartnerBids),
    {Group, _} = util:rand_list(Groups, 2),
    calc_match_pos_type(Other, Top5AlivePartnerBids, [{Pos, Group} | L]).

%% @doc 位面租借英雄保底机器人bid
-spec planes_match(#role{}, pos_integer(), list(), pos_integer()) -> pos_integer().
planes_match(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList},
    m_planes = #m_planes{load_partners = LoadPartners, partners_hp_radio = PartnerHpRadio}}, Pos, BidList, GroupId) ->
    SortPartners = util:keys_sort([#partner.power], PartnerList),
    Top5Partners = lists:sublist(SortPartners, 5),
    Power0 = lists:sum([Power0 || #partner{power = Power0} <- Top5Partners]) / length(Top5Partners),
    Power = max(Power0, ?planes_min_combat),
    %%选出位面存活的英雄 {战力前5的bid   全部存活的bid power}
    {Top5AlivePartnerBids, ALLAlivePartnerBidPower} = filter_planes_alive_partner(PartnerList, LoadPartners, PartnerHpRadio),
    Groups = get_planes_groups(Pos, Top5AlivePartnerBids),
    {Group, _} = util:rand_list(Groups, 2),
    RandList = planes_data:get_match_group_rand_list({GroupId, Group}),
    MatchPowers = planes_data:get_macth_limit_match_power_robot(Power),
    PlanesMinimumNum = ?planes_minimum_num,
    MatchList = match_planes_robot(MatchPowers, RandList, Power, 0, PlanesMinimumNum, [], BidList),
    case filter_new_match_list(MatchList, ALLAlivePartnerBidPower, []) of
        [] ->
            FinalList = planes_robot_data:get_all_robot_id_power(),
            case final_match(MatchPowers, Power, FinalList) of
                FinalId when is_integer(FinalId) ->
                    ?ERR("位面租借最后保底机器人[~ts]~w匹配战力~w匹配id~w", [Role#role.name, Role#role.id, Power, FinalId]),
                    to_sys_robot(planes_robot_data:get_loan_partner(FinalId), Pos);
                _ ->
                    ?ERR("位面租借最后保底机器人[~ts]~w匹配战力~w匹配失败", [Role#role.name, Role#role.id, Power]),
                    false
            end;
        NewMatchList ->
            {Id, _} = util:rand_list(NewMatchList, 2),
            to_sys_robot(planes_robot_data:get_loan_partner(Id), Pos)
    end.


%%最后保底匹配
final_match([{_, MinPowerPer, MaxPowerPer} | T], Power, FinalList) ->
    MinPower = round(Power * MinPowerPer / 1000),
    MaxPower = round(Power * MaxPowerPer / 1000),
    case [Id || {Id, PowerData} <- FinalList, PowerData >= MinPower, PowerData =< MaxPower] of
        [] ->
            final_match(T, Power, FinalList);
        List ->
            RandId = util:rand_list(List),
            RandId
    end;
final_match(_T, _Power, _FinalList) ->
    false.

%%选出位面存活的英雄 {战力前5的bid   全部存活的bid power}
filter_planes_alive_partner(PartnerList, LoadPartners, PartnerHpRadio) ->
    BidPowerList = get_alive_partner_bid_power(PartnerList ++ LoadPartners, PartnerHpRadio, []),
    SortBidPowerList = util:keys_sort([2], BidPowerList),
    Top5SortBids = [Top5Bid || {Top5Bid, _} <- lists:sublist(SortBidPowerList, 5)],
    ALLAlivePartnerBidPower = filter_same_bid(SortBidPowerList, []),
    {Top5SortBids, ALLAlivePartnerBidPower}.

%%得到全部存活的bid power
get_alive_partner_bid_power([], _PartnerHpRadio, BidPowerList) ->
    BidPowerList;
get_alive_partner_bid_power([#partner{id = PartnerId, bid = Bid, power = Power} | Rest], PartnerHpRadio, BidPowerList) ->
    case lists:keyfind(PartnerId, 1, PartnerHpRadio) of
        {_, 0} ->
            get_alive_partner_bid_power(Rest, PartnerHpRadio, BidPowerList);
        _ ->
            get_alive_partner_bid_power(Rest, PartnerHpRadio, [{Bid, Power} | BidPowerList])
    end;
get_alive_partner_bid_power([#planes_load_partner{pos =  PartnerId, bid = Bid, power = Power} | Rest], PartnerHpRadio, BidPowerList) ->
    case lists:keyfind({PartnerId, <<>>}, 1, PartnerHpRadio) of
        {_, 0} ->
            get_alive_partner_bid_power(Rest, PartnerHpRadio, BidPowerList);
        _ ->
            get_alive_partner_bid_power(Rest, PartnerHpRadio, [{Bid, Power} | BidPowerList])
    end;
get_alive_partner_bid_power([_Partner | Rest], PartnerHpRadio, BidPowerList) ->
    get_alive_partner_bid_power(Rest, PartnerHpRadio, BidPowerList);
get_alive_partner_bid_power(_Rest, _PartnerHpRadio, BidPowerList) ->
    BidPowerList.

%%去掉相同bid的 只要战力最高的
filter_same_bid([], FilterList) ->
    FilterList;
filter_same_bid([{Bid, Power} | Rest], FilterList) ->
    NewRest = [{RestBid, RestPower} || {RestBid, RestPower} <- Rest, RestBid =/= Bid],
    filter_same_bid(NewRest, [{Bid, Power} | FilterList]);
filter_same_bid(Rest, FilterList) ->
    Rest ++ FilterList.

%%去掉配表战力比自身英雄战力低的数据
filter_new_match_list([], _ALLAlivePartnerBidPower, NewMatchList) ->
    NewMatchList;
filter_new_match_list([{Id, Bid, Power, Radio} | Rest], ALLAlivePartnerBidPower, NewMatchList) ->
    case lists:keyfind(Bid, 1, ALLAlivePartnerBidPower) of
        {Bid, AlivePower} when AlivePower >= Power ->
            filter_new_match_list(Rest, ALLAlivePartnerBidPower, NewMatchList);
        _ ->
            filter_new_match_list(Rest, ALLAlivePartnerBidPower, [{Id, Radio} | NewMatchList])
    end;
filter_new_match_list(_Rest, _ALLAlivePartnerBidPower, NewMatchList) ->
    NewMatchList.

%%选组  位置4特殊处理
get_planes_groups(Pos = 4, Top5AlivePartnerBids) ->
    LocationIds = lists:flatten([partner_data:get_partner_location(Bid) || Bid <- Top5AlivePartnerBids]),
    Groups = planes_data:get_match_pos_rand_list(Pos),
    get_pos4_new_group(Groups, LocationIds, []);
get_planes_groups(Pos, _Top5AlivePartnerBids) ->
    planes_data:get_match_pos_rand_list(Pos).

%%给位置4处理权重加成
get_pos4_new_group([], _LocationIds, NewGroups) ->
    NewGroups;
get_pos4_new_group([{Group, Weight}| Rest], LocationIds, NewGroups) ->
    case Group of
        1 ->
            case length([1 || Id <- LocationIds, Id =:= Group]) < 3 of
                true ->
                    get_pos4_new_group(Rest, LocationIds, [{Group, Weight + 100} | NewGroups]);
                _ ->
                    get_pos4_new_group(Rest, LocationIds, [{Group, Weight} | NewGroups])
            end;
        2 ->
            case length([1 || Id <- LocationIds, Id =:= Group]) < 2 of
                true ->
                    get_pos4_new_group(Rest, LocationIds, [{Group, Weight + 100} | NewGroups]);
                _ ->
                    get_pos4_new_group(Rest, LocationIds, [{Group, Weight} | NewGroups])
            end;
        3 ->
            case length([1 || Id <- LocationIds, Id =:= Group]) < 1 of
                true ->
                    get_pos4_new_group(Rest, LocationIds, [{Group, Weight + 100} | NewGroups]);
                _ ->
                    get_pos4_new_group(Rest, LocationIds, [{Group, Weight} | NewGroups])
            end;
        4 ->
            case length([1 || Id <- LocationIds, Id =:= Group]) < 1 of
                true ->
                    get_pos4_new_group(Rest, LocationIds, [{Group, Weight + 100} | NewGroups]);
                _ ->
                    get_pos4_new_group(Rest, LocationIds, [{Group, Weight} | NewGroups])
            end;
        _ ->
            get_pos4_new_group(Rest, LocationIds, [{Group, Weight} | NewGroups])
    end;
get_pos4_new_group(Rest, _LocationIds, NewGroups) ->
    Rest ++ NewGroups.


match_planes_robot([], _RandList, _Power, _Num, _DataNum, MatchList, _BidList) ->
    MatchList;
match_planes_robot(_, _RandList, _Power, Num, DataNum, MatchList, _BidList) when Num > DataNum ->
    MatchList;
match_planes_robot([{_, MinPowerPer, MaxPowerPer} | T], RandList, Power, Num, DataNum, MatchList, BidList) ->
    MinPower = round(Power * MinPowerPer / 1000),
    MaxPower = round(Power * MaxPowerPer / 1000),
    NewMatchList = do_match_planes_robot(RandList, MinPower, MaxPower, [], BidList),
    match_planes_robot(T, RandList, Power, Num + length(NewMatchList), DataNum, MatchList ++ NewMatchList, BidList).

do_match_planes_robot([], _MinPower, _MaxPower, MatchList, _BidList) ->
    MatchList;
do_match_planes_robot([{Bid, Ratio} | T], MinPower, MaxPower, MatchList, BidList) ->
    case lists:member(Bid, BidList) of
        true ->
            do_match_planes_robot(T, MinPower, MaxPower, MatchList, BidList);
        _ ->
            L = planes_robot_data:get_all_loan_partner(Bid),
            L1 = [{Id, BidL, Power, Ratio} || {Id, Power, BidL} <- L, Power >= MinPower, Power =< MaxPower],
            do_match_planes_robot(T, MinPower, MaxPower, MatchList ++ L1, BidList)
    end.


%% @doc 匹配操作
-spec match_self_partner(#role{}, list()) -> {pos_integer(), pos_integer()}.
match_self_partner(_Role, _) -> [].

%% 第4位置权重计算
calc_career_add_pro(Role = #role{partner_bag = #partner_bag{partner_list = PL}, m_planes = #m_planes{partners_hp_radio = AllPartnerT}}) ->
    AllPartner = [P || P = #partner{id = Id} <- PL, list_util:keyfind(Id, AllPartnerT, 100) > 0 andalso is_integer(Id)],
    {MaxPowerPartners, _} = list_util:split(5, lists:reverse(lists:keysort(#partner.power, AllPartner))),
    Fun = fun(#partner{camp_type = CampType}, Acc) ->
        OldNum = list_util:keyfind(CampType, Acc, 0),
        lists:keystore(CampType, 1, Acc, {CampType, OldNum + 1})
    end,
    CampTypeNums= lists:foldl(Fun, [], MaxPowerPartners),
    case [CampTypeTemp || {CampTypeTemp, NumTemp} <- CampTypeNums, NumTemp >= 3] of
        [CampTypeTemp | _] ->
            [{CampTypeTemp, planes_data:get_const(planes_faction_weight)}];
        _ ->
            case [CampTypeTemp || {CampTypeTemp, NumTemp} <- CampTypeNums, NumTemp == 2] of
                L when length(L) >= 2 ->
                    [{CampTypeTemp, planes_data:get_const(planes_faction_weight)} || CampTypeTemp <- L];
                [_ | _] ->
                    OtherL = [CampTypeTemp || {CampTypeTemp, NumTemp} <- CampTypeNums, NumTemp =/= 2],
                    [{CampTypeTemp, planes_data:get_const(planes_faction_weight)} || CampTypeTemp <- OtherL];
                _ ->
                    []
            end
    end.
%% 公共权重计算 [{Bid, ProRio}]
calc_all_add_pro(#role{partner_bag = #partner_bag{partner_list = PartnerList},
    m_planes = #m_planes{load_partners = LoadPartners, partners_hp_radio = PartnerHpRadio}}, MatchPower, ALLAlivePartnerBidPower) ->
    {_Top5AlivePartnerBids, ALLAlivePartnerBidPower} = filter_planes_alive_partner(PartnerList, LoadPartners, PartnerHpRadio),
    [BidT || {BidT, PowerT} <- ALLAlivePartnerBidPower, PowerT > MatchPower].

%% 转换为随即库结构
to_partner_rand(RoleId, Partner = #partner{eqm = EqmData}) ->
    Eqm = [{ItemId, ItemBid, ItemType} || #item{id = ItemId, base_id = ItemBid, type = ItemType} <- EqmData],
    #partner_rand{
        bid = Partner#partner.bid
        ,role_id = RoleId
        ,name = Partner#partner.name
        ,lev = Partner#partner.lev
        ,star = Partner#partner.star
        ,break_lev = Partner#partner.break_lev
        ,use_skin = Partner#partner.use_skin
        ,all_attr = Partner#partner.all_attr
        ,base_attr = Partner#partner.base_attr
        ,skills = Partner#partner.skills
        ,break_skills = Partner#partner.break_skills
        ,set_skills = Partner#partner.set_skills
        ,eqms = Eqm
        ,artifacts = Partner#partner.artifacts
        ,holy_eqm = Partner#partner.holy_eqm
        ,end_time = Partner#partner.end_time
        ,dower_skill = Partner#partner.dower_skill
        ,power = Partner#partner.power
    }.

to_sys_robot(Data, Pos) ->
    Bid = maps:get(bid, Data),
    Skills = maps:get(skills, Data),
    {Skills1, SetSkills} = split_skills(Skills, [], []),
    #planes_load_partner{
       bid = Bid
       ,pos =  Pos
       ,lev = maps:get(lev, Data)
       ,star = maps:get(star, Data)
       ,power = maps:get(power, Data)
       ,break_lev = maps:get(break_lev, Data)
       ,skills = Skills1
       ,set_skills = SetSkills
       ,all_attr = to_attr(maps:get(attr, Data, []), #attr{})
       ,eqms = to_items(eqm, maps:get(eqm, Data, []))
       ,holy_eqm = to_items(holy_eqm, maps:get(holy_eqm, Data, []))
       ,artifacts = to_items(artifacts, maps:get(artifacts, Data, []))
    }.

split_skills([], Skills, SetSkills) ->
    {Skills, SetSkills};
split_skills([{Pos, Id} | T], Skills, SetSkills) ->
    split_skills(T, [{Pos, Id} | Skills], SetSkills);
split_skills([Id | T], Skills, SetSkills) ->
    split_skills(T, Skills, [Id | SetSkills]).

%%属性转换
to_attr([], Attr) ->
    Attr;
to_attr([{atk, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{atk = Val},
    to_attr(Rest, NewAttr);
to_attr([{hp_max, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{hp_max = Val, hp = Val},
    to_attr(Rest, NewAttr);
to_attr([{speed, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{speed = Val},
    to_attr(Rest, NewAttr);
to_attr([{def, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{def = Val},
    to_attr(Rest, NewAttr);
to_attr([{hit_rate, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{hit_rate = Val},
    to_attr(Rest, NewAttr);
to_attr([{crit_rate, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{crit_rate = Val},
    to_attr(Rest, NewAttr);
to_attr([{crit_ratio, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{crit_ratio = Val},
    to_attr(Rest, NewAttr);
to_attr([{dam, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{dam = Val},
    to_attr(Rest, NewAttr);
to_attr([{def_p, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{def_p = Val},
    to_attr(Rest, NewAttr);
to_attr([{def_s, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{def_s = Val},
    to_attr(Rest, NewAttr);
to_attr([{dodge_rate, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{dodge_rate = Val},
    to_attr(Rest, NewAttr);
to_attr([{hit_magic, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{hit_magic = Val},
    to_attr(Rest, NewAttr);
to_attr([{dodge_magic, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{dodge_magic = Val},
    to_attr(Rest, NewAttr);
to_attr([{res, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{res = Val},
    to_attr(Rest, NewAttr);
to_attr([{cure, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{cure = Val},
    to_attr(Rest, NewAttr);
to_attr([{be_cure, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{be_cure = Val},
    to_attr(Rest, NewAttr);
to_attr([{dam_p, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{dam_p = Val},
    to_attr(Rest, NewAttr);
to_attr([{res_p, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{res_p = Val},
    to_attr(Rest, NewAttr);
to_attr([{dam_s, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{dam_s = Val},
    to_attr(Rest, NewAttr);
to_attr([{res_s, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{res_s = Val},
    to_attr(Rest, NewAttr);
to_attr([{tenacity, Val} | Rest], Attr = #attr{}) ->
    NewAttr = Attr#attr{tenacity = Val},
    to_attr(Rest, NewAttr);
to_attr(_Rest, Attr) ->
    Attr.

to_items(Flag, L) -> 
    to_items(Flag, 1, L, []).
to_items(_Flag, _N, [], Items) ->
    Items;
to_items(Flag, N, [I | T], Items) ->
    to_items(Flag, N + 1, T, [to_item(Flag, N, I) | Items]).
to_item(artifacts, N, {BaseId, Attr, Extra}) ->
    {ok, [Item]} = item:make(BaseId, 1, 1),
    {N, Item#item{attr = Attr, extra = Extra}};
to_item(holy_eqm, _N, {BaseId, MainAttr}) ->
    {ok, [Item]} = item:make(BaseId, 1, 1),
    Item#item{main_attr = MainAttr};
to_item(eqm, _N, BaseId) ->
    #item_base{type = ItemType} = item_data:get(BaseId),
    {ItemType, BaseId, ItemType}.
