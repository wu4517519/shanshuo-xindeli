%%----------------------------------------------------
%% 组队竞技场判断模块
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_team_condition).
-export([
    check_creat/2
    ,check_can_join/2
    ,check_can_quit/2
    ,check_arena_team_state/2
    ,check_set_pos/2

    ,check_arena_team_open/0
    ,check_arena_team_open/1
    ,get_arena_state_info/0
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_team.hrl").

%% @doc 判断是否能创建队伍
-spec check_creat(#role{}, binary()) -> true | {false, binary()}.
check_creat(Role = #role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}, Name) ->
    case check_arena_team_state(Role, creat_team) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            NLen = string_util:string_width(Name),
            case keyword:check(name, Name) of
                false ->
                    {false, ?T("名字不合法")};
                _ when NLen =< 2 orelse NLen > 12 ->
                    {false, ?T("名字长度不对")};
                true ->
                    true
            end
    end;
check_creat(_Role, _Name) ->
    {false, ?T("您已经在队伍中")}.

%% @doc 组队竞技场阶段判断
-spec check_arena_team_state(#role{}, atom()) -> {false, binary()} | true.
check_arena_team_state(Role, Type) ->
    case check_arena_team_open(Role) of
        true ->
            case get_arena_state_info() of
                {_, _, _, StateName} when Type == creat_team andalso (StateName == open_team orelse StateName == open_combat) -> true;
                _ when Type == creat_team -> {false, ?T("只有在组队阶段和开战阶段才能创建队伍")};
                {_, _, _, StateName} when Type == join_team andalso (StateName == open_team orelse StateName == open_combat) -> true;
                _ when Type == join_team -> {false, ?T("只有在组队阶段和开战阶段才能加入队伍")};
                {_, _, _, StateName} when Type == search andalso (StateName == open_team orelse StateName == open_combat) -> true;
                _ when Type == search -> {false, ?T("只有在组队阶段和开战阶段才能搜索玩家")};
                {_, _, _, StateName} when Type == team_quit andalso (StateName == open_team orelse StateName == open_combat) -> true;
                _ when Type == team_quit -> {false, ?T("只有在组队阶段和开战阶段退出队伍")};
                _ ->
                    {false, ?T("参数错误")}
            end;
        _ ->
            {false, ?T("未达到组队竞技场开启条件")}
    end.

%% @doc 判断是否能退出队伍
-spec check_can_quit(#role{}, #arena_team{}) ->true | {false, binary()}.
check_can_quit(Role, TeamId = {_, _}) ->
    case arena_team_db:get_team_by_id(TeamId) of
        Team = #arena_team{team_pid = Pid} ->
            case check_can_quit(Role, Team) of
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {true, Pid}
            end;
        {false, Msg} ->
            {false, Msg}
    end;
check_can_quit(Role, #arena_team{team_pid = Pid, is_sign = IsSign}) ->
    case check_arena_team_open(Role) of
        true ->
            case get_arena_state_info() of
                {_, _, _, open_combat} when IsSign == ?true ->
                    {false, ?T("开战阶段时已报名的队伍不能退出")};
                _ ->
                    {true, Pid}
            end;
        _ ->
            {false, ?T("未达到组队竞技场开启条件")}
    end.

%% @doc 判断是否能加入队伍
-spec check_can_join(#arena_team_member{}, #arena_team{}) ->true | {false, binary()}.
check_can_join(Data, TeamId = {_, _}) ->
    case arena_team_db:get_team_by_id(TeamId) of
        Team = #arena_team{team_pid = Pid} ->
            case check_can_join(Data, Team) of
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {true, Pid}
            end;
        {false, Msg} ->
            {false, Msg}
    end;
check_can_join(Role = #role{id = RoleId, lev = Lev, power = Power}, Team) ->
    case check_arena_team_state(Role, join_team) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            check_can_join({RoleId, Lev, Power}, Team)
    end;
check_can_join(#arena_team_member{id = RoleId, lev = Lev, power = Power}, Team) ->
    check_can_join({RoleId, Lev, Power}, Team);
check_can_join({RoleId, Lev, Power}, #arena_team{team_limit_lev = LimitLev, team_limit_power = LimitPower, is_sign = IsSign, team_members = TemMembers}) ->
    MaxNum = ?arena_team_max_num,
    Num = length(TemMembers),
    MyTeamId = arena_team_db:get_role_team_id(RoleId),
    if
        MyTeamId =/= {0, <<>>} -> {false, ?T("您已经在队伍中~")};
        Lev < LimitLev -> {false, ?T("等级未达到限制等级")};
        Power < LimitPower -> {false, ?T("战力未达到限制战力")};
        Num >= MaxNum -> {false, ?T("队伍已满人")};
        IsSign == ?true -> {false, ?T("队伍已报名参赛")};
        true -> true
    end;
check_can_join(Date, Team) ->
    ?DEBUG("==~w", [Date]),
    {false, <<>>}.

%% @doc 判断阵容数据
-spec check_set_pos(list(), #arena_team{}) -> tuple().
check_set_pos(PosInfo, #arena_team{team_members = Members}) ->
    HideNum = length([IsHide ||{_, _, IsHide} <- PosInfo, IsHide == ?true]),
    PosList =lists:sort([Pos ||{_, Pos, _} <- PosInfo]),
    Flag1 = PosList == lists:usort(PosList),
    Flag2 = PosList == lists:sort([PosT ||{_, PosT, _} <- PosInfo, PosT =< ?arena_team_max_num andalso PosT > 0]),
    Flag3 = lists:sort([Id ||#arena_team_member{id = Id} <- Members]) == lists:sort([Id2 ||{Id2, _, _} <- PosInfo]),
    if
        HideNum > 1 -> {false, ?T("只能设置一个成员未隐藏")};
        Flag3 == false ->
            ?ERR("组队竞技场设置阵位参数错误,队员信息已发生变更:~w", [{Flag1, Flag2, Flag3, PosInfo}]),
            {false, <<>>};
        Flag1 == false orelse Flag2 == false orelse Flag3 == false ->
            ?ERR("组队竞技场设置阵位参数错误:~w", [{Flag1, Flag2, Flag3, PosInfo}]),
            {false, ?T("参数错误")};
        true -> true
    end.

%% @doc 获取组队竞技场阶段信息
-spec get_arena_state_info() -> tuple().
get_arena_state_info() ->
    {Period, Ts, TimeOut, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    {Period, Ts, TimeOut, StateName}.

%% @doc 是否达到组队竞技场开启的条件
-spec check_arena_team_open(#role{}) -> true | false.
check_arena_team_open(#role{lev = Lev}) ->
    Lev >= ?arena_team_open_lev andalso check_arena_team_open().
check_arena_team_open() -> true.