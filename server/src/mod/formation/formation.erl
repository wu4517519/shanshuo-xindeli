%%----------------------------------------------------
%% 阵法处理相关
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(formation).
-export([
    check_formation_pos_info/4
    ,check_formation_pos_info/5
    ,do_check_formation_pos_info/4
    ,get_sys_formation_power/2
    ,get_sys_formation/2
    ,init_sys_formation/2
    ,push_sys_formation/2
    ,set_sys_formation/5
    ,save_sys_formation/2
    ,get_in_formation_partners/2
]).
-include("common.hrl").
-include("role.hrl").
-include("formation.hrl").
-include("partner.hrl").

%% @doc 获取在指定阵法上的伙伴
-spec get_in_formation_partners(#role{} | #role_robot{}, pos_integer()) -> [#partner{}].
get_in_formation_partners(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}}, SysType) ->
    #formation_sys{pos_info = PosInfo} = get_sys_formation(Role, SysType),
    [P || P = #partner{id = Id} <- PartnerList, lists:keymember(Id, #formation_pos.id, PosInfo)];
get_in_formation_partners(Role = #role_robot{partners = PartnerList}, SysType) ->
    #formation_sys{pos_info = PosInfo} = get_sys_formation(Role, SysType),
    [P || P = #partner{id = Id} <- PartnerList, lists:keymember(Id, #formation_pos.id, PosInfo)].

%% @doc 检查位置阵法信息
-spec check_formation_pos_info(#role{}, FormationType::pos_integer(), list(), pos_integer()) -> {ok, list()} | {false, binary()}.
check_formation_pos_info(Role, FormationType, PosInfo, HallowsId) ->   %% 调用该方法校验的都是无法使用赋能英雄的
    check_formation_pos_info(Role, FormationType, PosInfo, HallowsId, ?FORMATION_SYS_TYPE_ARENA).  %% 使用竞技场阵容作为默认无法使用赋能英雄的阵法
check_formation_pos_info(Role = #role{m_formation = #m_formation{list = List}}, FormationType, PosInfo, HallowsId, SysType) ->
    case lists:member(FormationType, List) of
        false ->
            {false, ?T("相关阵法不存在或未激活")};
        _ ->
            case hallows:get_hallows(Role, HallowsId) of
                false when HallowsId =/= 0 ->
                    {false, ?T("未激活该圣器")};
                _ ->
                    CanResonate = lists:member(SysType, ?resonate_formation_sys_type),
                    check_formation_pos_info_(PosInfo, Role, [], [], CanResonate, false)
            end
    end.
check_formation_pos_info_([], _Role, L, _L2, _, IsNotLimit) ->
    case L == [] orelse IsNotLimit of %% 假如L为空，可能是布阵特性需要，由那边的具体功能来判断
         true ->
            {ok, L};
        _ ->
            {false, ?T("至少上阵一个非赋能英雄")}
    end;
check_formation_pos_info_([{_Pos, 0} | T], Role, L, L2, CanResonate, IsNotLimit) ->
    check_formation_pos_info_(T, Role, L, L2, CanResonate, IsNotLimit);
check_formation_pos_info_([{Pos, PId} | T], Role, L, L2, CanResonate, IsNotLimit) when Pos >= 1 andalso Pos =< 5 ->
    case lists:keymember(PId, #formation_pos.id, L) of
        true ->
            {false, ?T("伙伴重复上阵")};
        _ ->
            case partner_lib:get_partner(Role, PId) of
                #partner{end_time = EndTime} when EndTime =/= 0 andalso CanResonate == false ->
                    {false, ?T("赋能英雄不能参与该玩法")};
                #partner{bid = Bid, end_time = EndTime} ->
                    case lists:member(Bid, L2) of
                        false ->
                            case lists:keymember(Pos, #formation_pos.pos, L) of
                                true ->
                                    {false, ?T("一个位置只能上一个英雄")};
                                _ ->
                                    NewIsNotLimit = util:if_true(EndTime == 0, true, IsNotLimit),
                                    check_formation_pos_info_(T, Role, [#formation_pos{pos = Pos, id = PId} | L], [Bid | L2], CanResonate, NewIsNotLimit)
                            end;
                        _ ->
                            {false, ?T("不能同时上阵2个相同英雄")}
                    end;
                _ ->
                    {false, ?T("没有该伙伴")}
            end
    end;
check_formation_pos_info_(_, _Role, _L, _L2, _, _) ->
    {false, ?T("参数非法")}.

%% @doc 检查位置阵法信息
-spec do_check_formation_pos_info(#role{}, FormationType::pos_integer(), list(), pos_integer()) -> {ok, list()} | {false, binary()}.
do_check_formation_pos_info(Role = #role{m_formation = #m_formation{list = List}}, FormationType, PosInfo, HallowsId) ->
    case lists:member(FormationType, List) of
        false ->
            {false, ?T("相关阵法不存在或未激活")};
        _ ->
            case hallows:get_hallows(Role, HallowsId) of
                false when HallowsId =/= 0 ->
                    {false, ?T("未激活该圣器")};
                _ ->
                    do_check_formation_pos_info_(PosInfo, Role, [])
            end
    end.
do_check_formation_pos_info_([], _Role, L) ->
    {ok, L};
do_check_formation_pos_info_([{_Pos, 0} | T], Role, L) ->
    do_check_formation_pos_info_(T, Role, L);
do_check_formation_pos_info_([{Pos, PId} | T], Role, L) when Pos >= 1 andalso Pos =< 5 ->
    case lists:keymember(PId, #formation_pos.id, L) of
        true ->
            {false, ?T("伙伴重复上阵")};
        _ ->
            case lists:keymember(Pos, #formation_pos.pos, L) of
                true ->
                    {false, ?T("一个位置只能上一个英雄")};
                _ ->
                    do_check_formation_pos_info_(T, Role, [#formation_pos{pos = Pos, id = PId} | L])
            end
    end;
do_check_formation_pos_info_(_, _Role, _L) ->
    {false, ?T("参数非法")}.

%% @doc 获取系统阵法战力
-spec get_sys_formation_power(#role{}, pos_integer()) -> pos_integer().
get_sys_formation_power(Role, SysType) ->
    #formation_sys{pos_info = PosInfo} = get_sys_formation(Role, SysType),
    PIds = [PId || #formation_pos{id = PId} <- PosInfo],
    partner_lib:get_power(Role, PIds).

%% @doc 获取指定系统阵法
-spec get_sys_formation(#role{} | #role_robot{}, pos_integer()) -> #formation_sys{}.
get_sys_formation(Role = #role{m_formation = #m_formation{sys_formations = SysFormations}, partner_bag = #partner_bag{partner_list = PList}}, SysType) ->
    case lists:keyfind(SysType, #formation_sys.id, SysFormations) of 
        false ->
            init_sys_formation_(Role, SysType, sys_formation_init_mode(SysType));
        SysFormation ->
            case check_partner_has(SysFormation, PList) of
                RoomFormation = #formation_sys{pos_info = []} ->
                    case SysType =:= ?FORMATION_SYS_TYPE_ROLE_ROOM of
                        true ->
                            RoomFormation;
                        _ ->
                            init_sys_formation_(Role, SysType, sys_formation_init_mode(SysType))
                    end;
                NewSysFormation -> NewSysFormation
            end
    end;
get_sys_formation(Robot = #role_robot{m_formation = #m_formation{sys_formations = SysFormations, use_lineup = UseId, all_lineups = AllLine}, partners = PList}, SysType) ->
    case lists:keyfind(SysType, #formation_sys.id, SysFormations) of 
        false ->
            init_sys_formation_(Robot, SysType, sys_formation_init_mode(SysType));
        SysFormation ->
            case check_partner_has(SysFormation, PList) of
                #formation_sys{pos_info = []} ->
                    init_sys_formation_(Robot, SysType, sys_formation_init_mode(SysType));
                NewSysFormation -> NewSysFormation
            end
    end.

%% @doc 过滤不存在的伙伴
check_partner_has(SysFormation = #formation_sys{pos_info = PosInfo}, PList) ->
    NewPosInfo = [P || P <- PosInfo, lists:keymember(P#formation_pos.id, #partner.id, PList)],
    SysFormation#formation_sys{pos_info = NewPosInfo}.

%% @doc 初始化系统阵法
-spec init_sys_formation(#role{}, pos_integer()) -> #role{}.
init_sys_formation(Role = #role{m_formation = MFormation = #m_formation{sys_formations = SysFormations}}, SysType) ->
    SysFormation = init_sys_formation_(Role, SysType, sys_formation_init_mode(SysType)),
    Role#role{m_formation = MFormation#m_formation{sys_formations = lists:keystore(SysType, #formation_sys.id, SysFormations, SysFormation)}}.
%% 阵法初始化处理
init_sys_formation_(#role{partner_bag = #partner_bag{partner_list = PList}}, SysType, power) ->
    PList1 = util:keys_sort([#partner.power], PList),
    PosInfo = top5partners_pos_info(PList1, 0, [], []),
    #formation_sys{id = SysType, type = 1, pos_info = PosInfo};
init_sys_formation_(Role, SysType, new_endless) ->
    #formation_lineup{type = FormationType, hallows_id = HallowsId} =
        case lists:member(SysType, ?resonate_formation_sys_type) of
            true -> formation_lib:query_formation_info(Role);
            _ -> formation_lib:query_formation_info_without_resonate(Role)
        end,
    #formation_sys{id = SysType, type = FormationType, hallows_id = HallowsId};
init_sys_formation_(Role, SysType, _Mode) ->
    #formation_lineup{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} =
        case lists:member(SysType, ?resonate_formation_sys_type) of
            true -> formation_lib:query_formation_info(Role);
            _ -> formation_lib:query_formation_info_without_resonate(Role)
        end,
    #formation_sys{id = SysType, type = FormationType, pos_info = PosInfo, hallows_id = HallowsId}.

%% 前5英雄
top5partners_pos_info([], _, _, PosInfo) ->
    PosInfo;
top5partners_pos_info(_, 5, _, PosInfo) ->
    PosInfo;
top5partners_pos_info([#partner{id = PId, bid = Bid} | T], Pos, Bids, PosInfo) ->
    case lists:member(Bid, Bids) of 
        true ->
            top5partners_pos_info(T, Pos, Bids, PosInfo);
        _ ->
            top5partners_pos_info(T, Pos + 1, [Bid | Bids], [#formation_pos{pos = Pos + 1, id = PId} | PosInfo]) 
    end.

%% @doc 推送系统阵法
-spec push_sys_formation(#role{}, pos_integer()) -> ok.
push_sys_formation(Role, ?FORMATION_SYS_TYPE_CHAPTER) ->
    {ok, formation_lib:get_info(Role)};
push_sys_formation(Role, SysType = ?FORMATION_SYS_TYPE_EXPEDITION) ->
    {FormationType, PosInfo, HallowsId} = expedition:get_formation(Role, SysType),
    sys_conn:pack_send(11211, {SysType, FormationType, PosInfo, HallowsId});
push_sys_formation(Role, SysType = ?FORMATION_SYS_TYPE_HOLIDAY_BOSS_NEW) ->
    {FormationType, PosInfo, HallowsId} = holiday_boss_new:get_formation(Role, SysType),
    sys_conn:pack_send(11211, {SysType, FormationType, PosInfo, HallowsId});
push_sys_formation(Role, SysType) ->
    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = get_sys_formation(Role, SysType),
    sys_conn:pack_send(11211, {SysType, FormationType, PosInfo, HallowsId}).

%% @doc 设置系统阵法
-spec set_sys_formation(#role{}, pos_integer(), pos_integer(), list(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
set_sys_formation(Role, SysType, FormationType, PosInfo, HallowsId) ->
    CanEmpty = check_can_empty(SysType),
    case SysType =:= ?FORMATION_SYS_TYPE_ROLE_ROOM of
        true ->
            case do_check_formation_pos_info(Role, FormationType, PosInfo, HallowsId) of
                {false, Reason} ->
                    {false, Reason};
                {ok, _} when CanEmpty =:= undefined ->
                    {false, ?T("功能类型不存在")};
                {ok, []} when CanEmpty =:= false ->
                    {false, ?T("至少需要上阵一个英雄")};
                {ok, NewPosInfo} ->
                    set_sys_formation_(Role, SysType, FormationType, NewPosInfo, HallowsId)
            end;
        _ ->
            case check_formation_pos_info(Role, FormationType, PosInfo, HallowsId, SysType) of
                {false, Reason} ->
                    {false, Reason};
                {ok, _} when CanEmpty =:= undefined ->
                    {false, ?T("功能类型不存在")};
                {ok, []} when CanEmpty =:= false ->
                    {false, ?T("至少需要上阵一个英雄")};
                {ok, NewPosInfo} ->
                    set_sys_formation_(Role, SysType, FormationType, NewPosInfo, HallowsId)
            end
    end.
set_sys_formation_(Role, SysType = ?FORMATION_SYS_TYPE_ARENA, FormationType, PosInfo, HallowsId) ->
    arena:set_formation(Role, #formation_sys{id = SysType, type = FormationType, pos_info = PosInfo, hallows_id = HallowsId});
set_sys_formation_(Role, SysType = ?FORMATION_SYS_TYPE_ARENA_CHAMPION, FormationType, PosInfo, HallowsId) ->
    arena_champion:set_formation(Role, #formation_sys{id = SysType, type = FormationType, pos_info = PosInfo, hallows_id = HallowsId});
set_sys_formation_(Role, SysType = ?FORMATION_SYS_TYPE_ZS_WAR, FormationType, PosInfo, HallowsId) ->
    zs_war:set_formation(Role, #formation_sys{id = SysType, type = FormationType, pos_info = PosInfo, hallows_id = HallowsId});
set_sys_formation_(Role, SysType = ?FORMATION_SYS_TYPE_SKY_LADDER, FormationType, PosInfo, HallowsId) ->
    sky_ladder:set_formation(Role, #formation_sys{id = SysType, type = FormationType, pos_info = PosInfo, hallows_id = HallowsId});
set_sys_formation_(Role, SysType = ?FORMATION_SYS_TYPE_HOLIDAY_BOSS_NEW, FormationType, PosInfo, HallowsId) ->
    holiday_boss_new:set_formation(Role, #formation_sys{id = SysType, type = FormationType, pos_info = PosInfo, hallows_id = HallowsId});
set_sys_formation_(Role, SysType, FormationType, PosInfo, HallowsId) ->
    save_sys_formation(Role, #formation_sys{id = SysType, type = FormationType, pos_info = PosInfo, hallows_id = HallowsId}).


%% @doc 保护系统阵法
-spec save_sys_formation(#role{}, #formation_sys{}) -> {false, binary()} | {ok, #role{}}.
save_sys_formation(Role = #role{m_formation = MFormation = #m_formation{sys_formations = SysFormations}}, SysFormation = #formation_sys{id = SysType}) ->
    NRole = Role#role{m_formation = MFormation#m_formation{sys_formations = lists:keystore(SysType, #formation_sys.id, SysFormations, SysFormation)}},
    case SysType == ?FORMATION_SYS_TYPE_ARENA_TEAM of
        true -> arena_team_member:update_member(NRole, set_sys_formation);
        _ -> skip
    end,
    NRole1 = holiday_arena_team_lib:push_save_sys_formation(NRole),
    {ok, NRole1}.

%% @doc 初始化模式
%% sys_formation_init_mode(?FORMATION_SYS_TYPE_ADVENTURE) -> power;
sys_formation_init_mode(?FORMATION_SYS_TYPE_ENDLESS_WATER) -> new_endless;
sys_formation_init_mode(?FORMATION_SYS_TYPE_ENDLESS_FIRE) -> new_endless;
sys_formation_init_mode(?FORMATION_SYS_TYPE_ENDLESS_WIND) -> new_endless;
sys_formation_init_mode(?FORMATION_SYS_TYPE_ENDLESS_LIGHT_DARK) -> new_endless;
sys_formation_init_mode(_SysType) -> default.

%% @doc 是否可以为空处理
check_can_empty(?FORMATION_SYS_TYPE_ARENA) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ARENA_CHAMPION) -> false;
check_can_empty(?FORMATION_SYS_TYPE_GUILD_DUN) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ENDLESS) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ZS_WAR) -> false;
check_can_empty(?FORMATION_SYS_TYPE_SKY_LADDER) -> false;
check_can_empty(?FORMATION_SYS_TYPE_EXPEDITION) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ARENA_ELITE) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ELEMENT_WATER) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ELEMENT_FIRE) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ELEMENT_WIND) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ELEMENT_LIGHT) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ELEMENT_DARK) -> false;
check_can_empty(?FORMATION_SYS_TYPE_STAR_TOWER) -> false;
check_can_empty(?FORMATION_SYS_TYPE_HOLIDAY_BOSS) -> false;
check_can_empty(?FORMATION_SYS_TYPE_HOLIDAY_BOSS_NEW) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ADVENTURE_MINE_ATK) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ARENA_CLUSTER_CHAMPION) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ROLE_ROOM) -> true;
check_can_empty(?FORMATION_SYS_TYPE_HOLIDAY_TERM_BEGINS_ORDER) -> false;
check_can_empty(?FORMATION_SYS_TYPE_HOLIDAY_TERM_BEGINS_BOSS) -> false;
check_can_empty(?FORMATION_SYS_TYPE_GUILD_SECRET_AREA_BOSS) -> false;
check_can_empty(?FORMATION_SYS_TYPE_MONOPOLY_MAPS) -> false;
check_can_empty(?FORMATION_SYS_TYPE_MONOPOLY_DUNGEONS) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ARENA_TEAM) -> false;
check_can_empty(?FORMATION_SYS_TYPE_SECRET_DUN) -> false;
check_can_empty(?FORMATION_SYS_TYPE_HOLIDAY_NIAN) -> false;
check_can_empty(?FORMATION_SYS_TYPE_VALENTINE_BOSS) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ENDLESS_WATER) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ENDLESS_FIRE) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ENDLESS_WIND) -> false;
check_can_empty(?FORMATION_SYS_TYPE_ENDLESS_LIGHT_DARK) -> false;
check_can_empty(?FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM) -> false;
check_can_empty(?FORMATION_SYS_TYPE_PRACTISE_TOWER) -> false;
check_can_empty(_SysType) -> undefined.
