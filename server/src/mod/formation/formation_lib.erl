%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 28. 二月 2017 9:10
%%%-------------------------------------------------------------------
-module(formation_lib).

-include("formation.hrl").
-include("common.hrl").
-include("role.hrl").
-include("gain.hrl").
-include("combat.hrl").
-include("var.hrl").
-include("partner.hrl").
-include("trigger.hrl").
-include("item.hrl").
-include("endless.hrl").

%% API
-export([init/1
    ,login/1
    ,get_info/1
    ,fire/1
    ,set_formation/4
    ,combat_formation_info/1
    ,query_formation_info/1
    ,query_formation_info_without_resonate/1
    ,is_in_formation/2
    ,get_formation_lev/2
    ,gen_fight_pos/2
%%    ,push_ref_power/1
    ,list_partners/1
    ,list_partners/2
    ,replace_sys_formation/4
    , push_formation_list/3
    ,remove_resonate_partner/2
]).
-export([
    do_ref/0
    ,do_ref/1
]).

%% @doc 执行全服操作 兼容新阵法
do_ref() ->
    role_group:apply(world, {?MODULE, do_ref, []}).
do_ref(Role) ->
    NRole = fire(Role),
    {ok, NRole}.


%% @doc 初始化
-spec init(#role{}) -> #m_formation{}.
init(_Role) ->
    #m_formation{list = [?FIRST_FORMATION_TYPE], use_lineup = 1}.

%% @doc 登录处理
-spec login(#role{}) -> #role{}.
login(Role = #role{m_formation = MF = #m_formation{all_lineups = []}}) ->
    LineUp = init_lineup(Role),
%%    push_formation_info(Role, LineUp),
    NRole = fire(Role),
    {ok, NRole#role{m_formation = MF#m_formation{all_lineups = [LineUp], use_lineup = 1}}};
login(Role) ->
    NRole = fire(Role),
    {ok, NRole}.

%% @doc 获取上阵伙伴阵容
-spec list_partners(#role{}) -> list().
list_partners(#role{m_formation = #m_formation{all_lineups = AllLine, use_lineup = Id}}) ->
    case lists:keyfind(Id, #formation_lineup.id, AllLine) of
        #formation_lineup{pos_info = PosInfo} ->
            PosInfo1 = lists:keysort(#formation_pos.pos, PosInfo),
            [IdT|| #formation_pos{id = IdT}<-PosInfo1];
        _ ->
            []
    end.

%% @doc 获取上阵伙伴阵容
-spec list_partners(#role{}, pos_integer()) -> list().
list_partners(Role = #role{}, ?FORMATION_SYS_TYPE_CHAPTER) ->
    list_partners(Role);
list_partners(#role{m_formation = #m_formation{sys_formations = SysFormations}}, FormationType) ->
    case lists:keyfind(FormationType, #formation_sys.id, SysFormations) of
        #formation_sys{pos_info = PosInfo} ->
            [IdT|| #formation_pos{id = IdT}<-PosInfo];
        _ ->
            []
    end;
list_partners(#role_robot{m_formation = #m_formation{sys_formations = SysFormations}}, FormationType) ->
    case lists:keyfind(FormationType, #formation_sys.id, SysFormations) of
        #formation_sys{pos_info = PosInfo} ->
            [IdT|| #formation_pos{id = IdT}<-PosInfo];
        _ ->
            []
    end.

%% @doc 激活阵法
-spec fire(#role{}) -> {ok, #role{}}.
fire(Role = #role{lev = Lev, m_formation = MF = #m_formation{list = List}}) ->
    AllList = formation_data:get_all_formation(),
    DoList = AllList -- List,
    Fun = fun(Id, Acc) ->
        case formation_data:get_formation(Id) of
            #formation_data{need_lev = NeedLev} when Lev >= NeedLev ->
                [Id | Acc];
            _ ->
                Acc
        end
    end,
    NewList = lists:foldl(Fun, List, DoList),
    NewRole = Role#role{m_formation = MF#m_formation{list = NewList}},
    get_info(NewRole),
    NewRole.

%% @doc 请求阵法相关信息
-spec get_info(#role{}) -> #role{}.
get_info(Role = #role{m_formation = MF = #m_formation{all_lineups = []}}) ->
    LineUp = init_lineup(Role),
    NewRole = Role#role{m_formation = MF#m_formation{all_lineups = [LineUp], use_lineup = 1}},
    push_formation_info(NewRole, LineUp),
    NewRole;
get_info(Role = #role{m_formation = MF = #m_formation{all_lineups = AllLine, use_lineup = Id}}) ->
    case lists:keyfind(Id, #formation_lineup.id, AllLine) of
        LineUp = #formation_lineup{} ->
            push_formation_info(Role, LineUp),
            Role;
        _ ->
            [LineUp = #formation_lineup{id = Id}|_] = AllLine,
            NewRole = Role#role{m_formation = MF#m_formation{use_lineup = Id}},
            push_formation_info(Role, LineUp),
            NewRole
    end.
push_formation_info(Role, _LineUp) ->
    #formation_lineup{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation_lib:query_formation_info(Role),
    sys_conn:pack_send(11211, {?FORMATION_SYS_TYPE_CHAPTER, FormationType, PosInfo, HallowsId}).

%%%% 推送当前阵法战力
%%-spec push_ref_power(#role{}) -> ok.
%%push_ref_power(Role = #role{m_formation = #m_formation{use_lineup = Id, all_lineups = AllLine}}) ->
%%    case lists:keyfind(Id, #formation_lineup.id, AllLine) of
%%        false ->ok;
%%        #formation_lineup{pos_info = PosInfo} ->
%%            Power = lists:sum([get_power(Role, I) || I <- PosInfo]),
%%            role:pack_send(Role, 11205, {Power}),
%%            ok
%%    end.

%% @doc 设置自身阵法
-spec set_formation(#role{}, pos_integer(), list(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
set_formation(Role = #role{m_formation = MF = #m_formation{use_lineup = Id, all_lineups = AllLine}}, FormationType, PosInfo, HallowsId) ->
    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId, ?FORMATION_SYS_TYPE_CHAPTER) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, NewPosInfo} ->
            LineUp =
                case lists:keyfind(Id, #formation_lineup.id, AllLine) of
                    false ->
                        [T|_] = AllLine,
                        T;
                    T -> T
                end,
            NewLineUp = LineUp#formation_lineup{type = FormationType, pos_info = NewPosInfo, hallows_id = HallowsId},
%%            push_formation_info(Role, NewLineUp),
            {ok, Role#role{m_formation = MF#m_formation{all_lineups = lists:keystore(Id, #formation_lineup.id, AllLine, NewLineUp)}}}
    end.

%% @doc 请求战斗阵法相关信息
-spec combat_formation_info(#role{}) -> {FormationType::pos_integer(), FormationLev::pos_integer(), list(), #{}}.
combat_formation_info(Role) ->
    #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info(Role),
    FormationLev = get_formation_lev(Role, FormationType),
    FightPos = gen_fight_pos(PosInfo, FormationType),
    {FormationType, FormationLev, FightPos, #{hallows_id => HallowsId}}.

%% @doc 请求阵法信息
-spec query_formation_info(#role{}) -> #formation_lineup{}.
query_formation_info(Role = #role{m_formation = #m_formation{all_lineups = []}}) ->
    LineUp = init_lineup(Role),
    LineUp;
query_formation_info(Role = #role_robot{m_formation = #m_formation{use_lineup = Id, all_lineups = AllLine}}) ->
    case lists:keyfind(Id, #formation_lineup.id, AllLine) of
        LineUp = #formation_lineup{} ->
            LineUp;
        _ ->
            LineUp = init_lineup(Role),
            LineUp
    end;
query_formation_info(Role = #role{m_formation = #m_formation{use_lineup = Id, all_lineups = AllLine}}) ->
    case lists:keyfind(Id, #formation_lineup.id, AllLine) of
        LineUp = #formation_lineup{} ->
            LineUp;
        _ ->
            LineUp = init_lineup(Role),
            LineUp
    end.

%% 请求阵法信息（去除限时英雄）
-spec query_formation_info_without_resonate(#role{} | #role_robot{}) -> #formation_lineup{}.
query_formation_info_without_resonate(Role) ->
    LineUp0 = #formation_lineup{pos_info = PosInfo0} = query_formation_info(Role),
    PosInfo = remove_resonate_partner(PosInfo0, Role),
    LineUp0#formation_lineup{pos_info = PosInfo}.

%% @doc 获取阵法等级
-spec get_formation_lev(#role{} | #role_robot{}, Type::pos_integer()) -> Lev::pos_integer().
get_formation_lev(#role_robot{m_formation = #m_formation{list = List}}, FormationType) ->
    case lists:keyfind(FormationType, 1, List) of 
        {FormationType, FormationLev, _FormationExp} -> FormationLev;
        _ -> 1 
    end;
get_formation_lev(#role{m_formation = #m_formation{list = List}}, FormationType) ->
    case lists:keyfind(FormationType, 1, List) of 
        {FormationType, FormationLev, _FormationExp} -> FormationLev;
        _ -> 1 
    end.

%% @doc 判断是否在阵上
is_in_formation(_Role, _PartnerId) ->
    false.

%% @doc 判断玩法阵法战力是否低于常规战力10%，若是则替换成常规阵法
-spec replace_sys_formation(#role{}, pos_integer(), pos_integer(), list()) -> {pos_integer(), pos_integer()}.
replace_sys_formation(Role = #role{m_formation = #m_formation{all_lineups = AllLine, use_lineup = Id}}, CombatType, FormationType, PosInfo)
    when CombatType =:= ?COMBAT_TYPE_ARENA orelse CombatType =:= ?COMBAT_TYPE_ARENA_CHAMPION orelse CombatType =:= ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION ->
    Lev = formation_lib:get_formation_lev(Role, FormationType),
    PIds = [PId || #formation_pos{id = PId} <- PosInfo],
    SysPower = partner_lib:get_power(Role, PIds),
    case lists:keyfind(Id, #formation_lineup.id, AllLine) of
        false ->
            {FormationType, Lev, PosInfo};
        #formation_lineup{power = LineupPower, pos_info = NPosInfo, type = NewFormationType} ->
            NewLev = formation_lib:get_formation_lev(Role, NewFormationType),
            NewLineupPower = LineupPower,
            case NewLineupPower >= util:round(SysPower * 1.1) of
                true ->
                    {NewFormationType, NewLev, NPosInfo};
                _ ->
                    {FormationType, Lev, PosInfo}
            end
    end;
replace_sys_formation(Role = #role{m_formation = #m_formation{all_lineups = AllLine, use_lineup = Id}}, _, FormationType, PosInfo) ->
    Lev = formation_lib:get_formation_lev(Role, FormationType),
    PIds = [PId || {_, PId} <- PosInfo],
    SysPower = partner_lib:get_power(Role, PIds),
    case lists:keyfind(Id, #formation_lineup.id, AllLine) of
        false ->
            {FormationType, Lev, PosInfo};
        #formation_lineup{power = LineupPower, pos_info = NPosInfo, type = NewFormationType} ->
            NewLev = formation_lib:get_formation_lev(Role, NewFormationType),
            NewLineupPower = LineupPower,
            case NewLineupPower >= util:round(SysPower * 1.1) of
               true ->
                   NewPosInfo = [{Pos, PId} || #formation_pos{pos = Pos, id = PId} <- NPosInfo],
                   {NewFormationType, NewLev, NewPosInfo};
               _ ->
                   {FormationType, Lev, PosInfo}
            end
    end;
replace_sys_formation(Role = #role_robot{m_formation = #m_formation{all_lineups = AllLine, use_lineup = Id}}, CombatType, FormationType, PosInfo)
    when CombatType =:= ?COMBAT_TYPE_ARENA orelse CombatType =:= ?COMBAT_TYPE_ARENA_CHAMPION orelse CombatType =:= ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION ->
    Lev = formation_lib:get_formation_lev(Role, FormationType),
    PIds = [PId || #formation_pos{id = PId} <- PosInfo],
    SysPower = partner_lib:get_power(Role, PIds),
    case lists:keyfind(Id, #formation_lineup.id, AllLine) of
        false ->
            {FormationType, Lev, PosInfo};
        #formation_lineup{power = LineupPower, pos_info = NPosInfo, type = NewFormationType} ->
            NewLev = formation_lib:get_formation_lev(Role, NewFormationType),
            NewLineupPower = LineupPower,
            case NewLineupPower >= util:round(SysPower * 1.1) of
                true ->
                    {NewFormationType, NewLev, NPosInfo};
                _ ->
                    {FormationType, Lev, PosInfo}
            end
    end;
replace_sys_formation(Role = #role_robot{m_formation = #m_formation{all_lineups = AllLine, use_lineup = Id}}, _, FormationType, PosInfo) ->
    Lev = formation_lib:get_formation_lev(Role, FormationType),
    PIds = [PId || {_, PId} <- PosInfo],
    SysPower = partner_lib:get_power(Role, PIds),
    case lists:keyfind(Id, #formation_lineup.id, AllLine) of
        false ->
            {FormationType, Lev, PosInfo};
        #formation_lineup{power = LineupPower, pos_info = NPosInfo, type = NewFormationType} ->
            NewLev = formation_lib:get_formation_lev(Role, NewFormationType),
            NewLineupPower = LineupPower,
            case NewLineupPower >= util:round(SysPower * 1.1) of
                true ->
                    NewPosInfo = [{Pos, PId} || #formation_pos{pos = Pos, id = PId} <- NPosInfo],
                    {NewFormationType, NewLev, NewPosInfo};
                _ ->
                    {FormationType, Lev, PosInfo}
            end
    end.

%% 获取多阵法数据
-spec push_formation_list(#role{}, list(), list()) -> list().
push_formation_list(_Role, [], AccIds) ->
    sys_conn:pack_send(11213, {AccIds}),
    ok;
push_formation_list(Role, [?FORMATION_SYS_TYPE_CHAPTER|Other], AccIds) ->
    #formation_lineup{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = query_formation_info(Role),
    push_formation_list(Role, Other, [{?FORMATION_SYS_TYPE_CHAPTER,FormationType, PosInfo, HallowsId} |AccIds]);
push_formation_list(Role, [SysType|Other], AccIds) ->
    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, SysType),
    push_formation_list(Role, Other, [{SysType,FormationType, PosInfo, HallowsId} |AccIds]).

%%%% ..................internal...............................
init_lineup(Role) ->
    LineUp0 = #formation_lineup{pos_info = init_pos_info(Role)},
    calc_lineup_power(Role, LineUp0).

init_pos_info(Role) ->
    Partners = partners_for_init_formation(Role),
    top_partners_pos_info(Partners, 0, [], []).

top_partners_pos_info([], _, _, PosInfo) ->
    PosInfo;
top_partners_pos_info(_, ?FORMATION_MAX_POS, _, PosInfo) ->
    PosInfo;
top_partners_pos_info([#partner{id = PId, bid = Bid} | T], Pos, Bids, PosInfo) ->
    case lists:member(Bid, Bids) of 
        true ->
            top_partners_pos_info(T, Pos, Bids, PosInfo);
        _ ->
            top_partners_pos_info(T, Pos + 1, [Bid | Bids], [#formation_pos{pos = Pos + 1, id = PId} | PosInfo]) 
    end.

partners_for_init_formation(#role{partner_bag = #partner_bag{partner_list = PartnerList}}) ->
    lists:reverse(lists:keysort(#partner.power, PartnerList));
partners_for_init_formation(#role_robot{partners = PartnerList}) ->
    lists:reverse(lists:keysort(#partner.power, PartnerList)).

calc_lineup_power(Role, LineUp = #formation_lineup{pos_info = PosInfo}) ->
    Power = lists:sum([get_power(Role, I) || I <- PosInfo]),
    LineUp#formation_lineup{power = Power}.

get_power(Role, #formation_pos{id = Id}) when Id > 0 ->
    partner_lib:get_power(Role, Id);
get_power(_Role, _) -> 0.

gen_fight_pos(PosInfo, FormationType) ->
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Fun = fun(FormationPos) ->
        to_formation_fight_info(FormationPos, FightPos)
          end,
    lists:filtermap(Fun, PosInfo).

to_formation_fight_info(#formation_pos{pos = 0}, _FightPos) ->
    false;
to_formation_fight_info(#formation_pos{pos = Pos, id = PId}, FightPos) ->
    to_formation_fight_info({Pos, PId}, FightPos);
to_formation_fight_info({0, _PId}, _FightPos) ->
    false;
to_formation_fight_info({Pos, PId}, FightPos) ->
    Pos1 = list_util:keyfind(Pos, FightPos),
    {true, #formation_fight_info{
        pos = Pos
        ,fight_pos = Pos1
        ,id = PId
    }};
to_formation_fight_info({Pos, _, _, PId}, FightPos) ->
    Pos1 = list_util:keyfind(Pos, FightPos),
    {true, #formation_fight_info{
        pos = Pos
        ,fight_pos = Pos1
        ,id = PId
    }}.

to_formation_base_p(#role{m_formation = #m_formation{list = List}}, #formation_lineup{type = Type, hallows_id = HallowsId, power = Power, pos_info = PosInfo}) ->
    #formation_base_p{
        id = Type
        ,pos_info = PosInfo
        ,power = Power
        ,formation_list = List
        ,hallows_id = HallowsId
    }.

%% 去除阵容中的限时英雄
-spec remove_resonate_partner(list(), #role{} | #role_robot{}) -> list().
remove_resonate_partner(PosInfo, Role) ->
    do_remove_resonate_partner(PosInfo, [], Role).
do_remove_resonate_partner([], PosInfo, _Role) ->
    PosInfo;
do_remove_resonate_partner([P = #formation_pos{id = Id} | Other], PosInfo, Role) ->
    case partner_lib:get_partner(Role, Id) of
        #partner{end_time = EndTime} when EndTime == 0 ->
            do_remove_resonate_partner(Other, [P | PosInfo], Role);
        _ ->
            do_remove_resonate_partner(Other, PosInfo, Role)
    end.
