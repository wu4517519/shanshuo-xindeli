%%----------------------------------------------------
%% 活动组队竞技场匹配进程
%%
%% @author liufenglin/240039421@qq.com
%%----------------------------------------------------
-module(holiday_arena_team_match_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-export([
    do_open_match_pro/0
    ,info/2
    ,do_match/6
]).
-include("common.hrl").
-include("holiday_arena_team.hrl").
-include("role.hrl").
-include("sprite.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("guild_skill.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

do_open_match_pro() ->
    do_open_match_pro(10).

%% 启动精英赛匹配进程
do_open_match_pro(0) -> ok;
do_open_match_pro(N) ->
    holiday_arena_team_match_mgr:start_link(N),
    do_open_match_pro(N - 1).

%% 匹配进程名
tab(1) -> holiday_arena_team_match_mgr_1;
tab(2) -> holiday_arena_team_match_mgr_2;
tab(3) -> holiday_arena_team_match_mgr_3;
tab(4) -> holiday_arena_team_match_mgr_4;
tab(5) -> holiday_arena_team_match_mgr_5;
tab(6) -> holiday_arena_team_match_mgr_6;
tab(7) -> holiday_arena_team_match_mgr_7;
tab(8) -> holiday_arena_team_match_mgr_8;
tab(9) -> holiday_arena_team_match_mgr_9;
tab(10) -> holiday_arena_team_match_mgr_10;
tab(N) when N > 10 -> tab(N rem 10 + 1).

%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc Info信息请求
info({Rid, _}, Info) ->
    info(Rid, Info);
info(Rid, Info) ->
    LoaclName = tab(Rid),
    LoaclName ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link(Num) ->
    LocalName = list_to_atom(lists:concat(["holiday_arena_team_match_mgr_", Num])),
    gen_server:start_link({local, LocalName}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    put(idx, 0),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Request]), _Reason),
            {reply, {false, ?T("执行出错")}, State}
    end.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(Info, State) ->
    case catch do_handle_info(Info, State) of
        {noreply, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
            {noreply, State}
    end.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 执行同步方法
do_handle_call({apply, M, F, A}, _From, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {reply, {false, ?T("执行错误")}, State}
    end;

do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {noreply, State}
    end;
%% 处理匹配
do_handle_info({RolePid, RoleId, MaxPower, MainId, ExcludeAtkList, ExcludeDefList}, State) ->
%%    erlang:send_after(util:rand(3000, 5000), self(), {match, RolePid, RoleId, MaxPower, MainId, ExcludeAtkList, ExcludeDefList}),
    self() ! {match, match, RolePid, RoleId, MaxPower, MainId, ExcludeAtkList, ExcludeDefList},
    {noreply, State};
do_handle_info({ref_match, RolePid, RoleId, MaxPower, MainId, ExcludeAtkList, ExcludeDefList}, State) ->
    erlang:send_after(util:rand(3000, 5000), self(), {match, ref_match, RolePid, RoleId, MaxPower, MainId, ExcludeAtkList, ExcludeDefList}),
    {noreply, State};
do_handle_info({match, Type, RolePid, RoleId, MaxPower, MainId, ExcludeAtkList, ExcludeDefList}, State) ->
    Idx = put(idx, get(idx) + 1),
    big_world_lib:cast(MainId, ?MODULE, do_match, [self(), Idx, RoleId, MaxPower, ExcludeAtkList, ExcludeDefList]),
    put({idx, Idx}, {RoleId, RolePid, Type, erlang:send_after(5000, self(), {match_timeout_fail, Idx})}),
    {noreply, State};

%% 匹配失败
do_handle_info({match_timeout_fail, Idx}, State) ->
    case erase({idx, Idx}) of
        {RoleId, RolePid, ref_match, _TimeRef} ->
            ?ERR("match_timeout_fail===>~w ~w", [Idx, RoleId]),
            role_lib:cast(by_pid, RolePid, {holiday_arena_team_lib, match_over, [{false, ref_match, ?T("匹配超时")}]});
        {RoleId, RolePid, _Type, _TimeRef} ->
            ?ERR("match_timeout_fail===>~w ~w", [Idx, RoleId]),
            role_lib:cast(by_pid, RolePid, {holiday_arena_team_lib, match_over, [{false, ?T("匹配超时")}]});
        _ -> skip
    end,
    {noreply, State};

%% 获取结果返回
do_handle_info({match_ret, Idx, AtkIds, DefIds}, State) ->
    case erase({idx, Idx}) of
        {_RoleId, RolePid, ref_match, TimeRef} ->
            catch erlang:cancel_timer(TimeRef),
            case to_team_member_defense(AtkIds, []) of
                {ok, NewAtkDefense} ->
                    case to_team_member_defense(DefIds, []) of
                        {ok, NewDefDefense} ->
                            role_lib:cast(by_pid, RolePid, {holiday_arena_team_lib, match_over, [{true, ref_match, NewAtkDefense, NewDefDefense}]});
                        _ ->
                            role_lib:cast(by_pid, RolePid, {holiday_arena_team_lib, match_over, [{false, ref_match, ?T("匹配失败")}]})
                    end;
                _ ->
                    role_lib:cast(by_pid, RolePid, {holiday_arena_team_lib, match_over, [{false, ref_match, ?T("匹配失败")}]})
            end;
%%            AtkDefense = [to_team_member_defense(Data)|| Data <- AtkIds],
%%            DefDefense = [to_team_member_defense(Data)|| Data <- DefIds],
%%            role_lib:cast(by_pid, RolePid, {holiday_arena_team_lib, match_over, [{true, ref_match, AtkDefense, DefDefense}]});
        {_RoleId, RolePid, _Type, TimeRef} ->
            catch erlang:cancel_timer(TimeRef),
            case to_team_member_defense(AtkIds, []) of
                {ok, NewAtkDefense} ->
                    case to_team_member_defense(DefIds, []) of
                        {ok, NewDefDefense} ->
                            role_lib:cast(by_pid, RolePid, {holiday_arena_team_lib, match_over, [{true, NewAtkDefense, NewDefDefense}]});
                        _ ->
                            role_lib:cast(by_pid, RolePid, {holiday_arena_team_lib, match_over, [{false, ?T("匹配失败")}]})
                    end;
                _ ->
                    role_lib:cast(by_pid, RolePid, {holiday_arena_team_lib, match_over, [{false, ?T("匹配失败")}]})
            end;
%%            AtkDefense = [to_team_member_defense(Data)|| Data <- AtkIds],
%%            DefDefense = [to_team_member_defense(Data)|| Data <- DefIds],
%%            role_lib:cast(by_pid, RolePid, {holiday_arena_team_lib, match_over, [{true, AtkDefense, DefDefense}]});
        _ -> skip
    end,
    {noreply, State};
do_handle_info(_Info, State) ->
    {noreply, State}.

do_match(MatchPid, Idx, RoleId, MaxPower, ExcludeAtkList, ExcludeDefList) ->
    #holiday_arena_team_role{score_lev = ScoreLev, rank = Rank, score = Score} = holiday_arena_team_db:get_team_role(RoleId),
    IsOnlyRank = Score >= holiday_arena_team_data:get_const(team_integral_min) andalso Rank =< 30 andalso Rank > 0,
    AtkHolidayRoleLists = match_atk(RoleId, MaxPower, ScoreLev, Rank, ExcludeAtkList, IsOnlyRank),
    DefHolidayRoleLists = match_def(MaxPower, ScoreLev, Rank, [Id || #holiday_arena_team_defense_role{id = Id} <- AtkHolidayRoleLists] ++ ExcludeDefList, IsOnlyRank),
    MatchPid ! {match_ret, Idx, AtkHolidayRoleLists, DefHolidayRoleLists}.
match_atk(RoleId, MaxPower, ScoreLev, Rank, ExcludeList, IsOnlyRank) ->
    L =
    case ets:lookup(holiday_arena_role_team, RoleId) of
        [#holiday_arena_team_team{team_role_id = TeamRoleId, is_leader = IsLeader, pos = Pos} | _] ->
            HolidayRole1 = holiday_arena_team_db:get_team_role(RoleId),
            HolidayRole2 = holiday_arena_team_db:get_team_role(TeamRoleId),
            [{HolidayRole1, IsLeader, Pos}, {HolidayRole2, util:if_true(IsLeader == ?true, ?false, ?true), util:if_true(Pos == 1, 2, 1)}];
        _ ->
            HolidayRole1 = holiday_arena_team_db:get_team_role(RoleId),
            [{HolidayRole1, ?true, 1}]
    end,
    L2 = do_match_(3 - length(L), [], MaxPower, ScoreLev, Rank, ExcludeList ++ [Id || {#holiday_arena_team_role{id = Id}, _, _} <- L], 1, IsOnlyRank, IsOnlyRank),
    Fun = fun(Data, {Pos, Acc}) ->
        case Pos > 3 of
            true -> {Pos, Acc};
            _ -> {Pos + 1, [{Data, ?false, Pos} | Acc]}
        end
    end,
    {_, L2_2} = lists:foldl(Fun, {length(L) + 1, []}, L2),
    MatchL = L ++ L2_2,
    [to_team_member(HolidayRole, IsLeasderT, PosT) || {HolidayRole, IsLeasderT, PosT} <- MatchL].
match_def(MaxPower, ScoreLev, Rank, ExcludeList, IsOnlyRank) ->
    [LeaderRole | OtherL] = do_match_(3, [], MaxPower, ScoreLev, Rank, ExcludeList, 10, IsOnlyRank, false),
    [Pos | PosList] = list_util:shuffle(lists:seq(1, 3)),
    Fun = fun(Data, {PosListT, Acc}) ->
        case PosListT of
            [PosT | Other] -> {Other, [{Data, ?false, PosT} | Acc]};
            _ -> {PosListT, Acc}
        end
    end,
    {_, L2} = lists:foldl(Fun, {PosList, [{LeaderRole, ?true, Pos}]}, OtherL),
    [to_team_member(HolidayRole, IsLeasderT, PosT) || {HolidayRole, IsLeasderT, PosT} <- L2].
do_match_(Num, MatchList, MaxPower, ScoreLev, Rank, ExcludeList, RobotId, IsOnlyRank, IsLimitRank) ->
    {PowerRiosT, RankRios} = holiday_arena_team_data:get_match_info(ScoreLev),
    PowerRios = util:if_true(IsOnlyRank, [{1, 0, 99999999}], PowerRiosT),
    MatchL =  do_match2_(1, Num, PowerRios, RankRios, MaxPower, ScoreLev, ScoreLev, Rank, ExcludeList, [], IsLimitRank),
    MatchNum = length(MatchL),
    case MatchNum >= Num of
        true ->
            MatchL1 = list_util:rand_more2(MatchL, Num),
            MatchList ++ MatchL1;
        _ ->
            MatchL2 = do_match2_(1, Num, PowerRios, RankRios, MaxPower, ScoreLev - 1, ScoreLev + 1, Rank, ExcludeList, [], IsLimitRank),
            MatchNum2 = length(MatchL2),
            case MatchNum2 >= Num of
                true ->
                    MatchL3 = list_util:rand_more2(MatchL2, Num),
                    MatchList ++ MatchL3;
                _ ->
                    RobotNum = Num - MatchNum2,
                    MatchList ++ MatchL2 ++ do_match_robot(RobotNum, MaxPower, ScoreLev, RobotId)
            end
    end.
do_match2_(Round, Num, PowerRios, RankRios, MaxPower, MinScoreLev, MaxScoreLev, Rank, ExcludeList, MatchList, IsLimitRank) ->
    case lists:keyfind(Round, 1, PowerRios) of
        false -> MatchList;
        {_, MinPowerRio, MaxPowerRio} ->
            LimitMinMatchPower = trunc(MinPowerRio * MaxPower * 0.001),
            LimitMaxMatchPower = trunc(MaxPowerRio * 0.001 * MaxPower),
            MatchL = do_match3_(1, Num, LimitMinMatchPower, LimitMaxMatchPower, RankRios, MinScoreLev, MaxScoreLev, Rank, ExcludeList, [], IsLimitRank),
            MatchIds = [IdT || #holiday_arena_team_role{id = IdT} <- MatchL],
            MatchNum = length(MatchIds),
            ?DEBUG("匹配调试:~w", [{Round, MinPowerRio, MaxPowerRio, MaxPower, MatchNum}]),
            case MatchNum >= Num of
                true ->
                    MatchL1 = list_util:rand_more2(MatchL, Num),
                    MatchList ++ MatchL1;
                _ ->
                    do_match2_(Round + 1, Num - MatchNum, PowerRios, RankRios, MaxPower, MinScoreLev, MaxScoreLev, Rank, ExcludeList ++ MatchIds, MatchList ++ MatchL, IsLimitRank)
            end
    end.
do_match3_(Round, Num, LimitMinMatchPower, LimitMaxMatchPower, RankRios, MinScoreLev, MaxScoreLev, Rank, ExcludeList, MatchList, IsLimitRank) ->
    case lists:keyfind(Round, 1, RankRios) of
        false -> MatchList;
        {_, MinRankRio, MaxRankRio} ->
            LimitMinRank = trunc(MinRankRio * Rank * 0.001),
            LimitMaxRank = trunc(MaxRankRio * 0.001 * Rank),
            DoFun = case IsLimitRank of
                        false ->
                            ets:fun2ms(fun(HolidayRole = #holiday_arena_team_role{power = MatchPowerT, team_power = TeamPower, rank = RankT, score_lev = ScoreLev})
                                when MatchPowerT =< LimitMaxMatchPower
                                andalso MatchPowerT >= LimitMinMatchPower
                                andalso ScoreLev >= MinScoreLev
                                andalso ScoreLev =< MaxScoreLev
                                andalso RankT >= LimitMinRank
                                andalso RankT =< LimitMaxRank
                                andalso TeamPower >= MatchPowerT * 0.8
                                -> HolidayRole
                            end);
                        _ ->
                            ets:fun2ms(fun(HolidayRole = #holiday_arena_team_role{power = MatchPowerT, team_power = TeamPower, rank = RankT, score_lev = ScoreLev})
                                when MatchPowerT =< LimitMaxMatchPower
                                andalso MatchPowerT >= LimitMinMatchPower
                                andalso ScoreLev >= MinScoreLev
                                andalso ScoreLev =< MaxScoreLev
                                andalso RankT >= LimitMinRank
                                andalso RankT =< LimitMaxRank
                                andalso TeamPower >= MatchPowerT * 0.8
                                andalso RankT =/= (Rank + 1)
                                andalso RankT =/= (Rank - 1)
                                -> HolidayRole
                            end)
            end,
            case ets:select(holiday_arena_team_role, DoFun, 20) of
                {L, _} ->
                    MatchL = [Data || Data = #holiday_arena_team_role{id = IdT} <- L, not lists:member(IdT, ExcludeList)],
                    MatchIds = [IdT || #holiday_arena_team_role{id = IdT} <- MatchL],
                    MatchNum = length(MatchL),
                    ?DEBUG("匹配:~w", [{LimitMinMatchPower, LimitMaxMatchPower, LimitMinRank, LimitMaxRank, MinScoreLev, MaxScoreLev, Rank, ExcludeList, MatchNum}]),
                    case MatchNum >= Num of
                        true ->
                            MatchL1 = list_util:rand_more2(MatchL, Num),
                            MatchList ++ MatchL1;
                        _ ->
                            do_match3_(Round + 1, Num - MatchNum, LimitMinMatchPower, LimitMaxMatchPower, RankRios, MinScoreLev, MaxScoreLev, Rank, ExcludeList ++ MatchIds, MatchList ++ MatchL, IsLimitRank)
                    end;
                _ ->
                    do_match3_(Round + 1, Num, LimitMinMatchPower, LimitMaxMatchPower, RankRios, MinScoreLev, MaxScoreLev, Rank, ExcludeList, MatchList, IsLimitRank)
            end
    end.

%% 匹配机器人数据
do_match_robot(RobotNum, MaxPower, ScoreLev, RobotId) ->
    RobotInfo = holiday_arena_team_data:get_robot_list(ScoreLev),
    case [RobotIdsT || {RobotIdsT, MinPowerT, MaxPowerT}<- RobotInfo, MaxPower >= MinPowerT andalso MaxPower < MaxPowerT] of
        [AllRobotIds | _] ->
            do_match_robot_(RobotNum, AllRobotIds, [], RobotId);
        _ when RobotInfo =/= []->
            ?ERR("该段位，战力找不到在区间内的机器人配置~w", [{ScoreLev, MaxPower}]),
            [{AllRobotIds, _, _} | _] = RobotInfo,
            do_match_robot_(RobotNum, AllRobotIds, [], RobotId);
        _ ->
            ?ERR("该段位找不到机器人配置~w", [ScoreLev]),
            []
    end.
do_match_robot_(RobotNum, _AllRobotIds, MatchList, _RobotId) when RobotNum =< 0 -> MatchList;
do_match_robot_(RobotNum, AllRobotIds, MatchList, RobotRoleId) ->
    {RobotId, _} = util:rand_list(AllRobotIds, 2),
    MatchRole = #holiday_arena_team_role{id = {RobotId * 100 + RobotRoleId, <<"robot">>}},
    do_match_robot_(RobotNum - 1, AllRobotIds, [MatchRole | MatchList], RobotRoleId + 1).

%% 结构转换
to_team_member(#holiday_arena_team_role{id = RoleId, name = Name, face_id = FaceId, team_power = TeamPower, avatar_bid = AvatarBid,lev = Lev,
    face_update_time = FaceUpdateTime, face_file = FaceFile, rank = Rank, score_lev = ScoreLev, score = Score}, IsLeader, Pos) ->
    #holiday_arena_team_defense_role{
        id = RoleId
        ,name = Name
        ,face_id = FaceId
        ,power = TeamPower
        ,avatar_bid = AvatarBid
        ,lev = Lev
        ,pos = Pos
        ,rank = Rank
        ,score = Score
        ,score_lev = ScoreLev
        ,face_update_time = FaceUpdateTime
        ,face_file = FaceFile
        ,is_leader = IsLeader
    }.
to_team_member_defense([], L) -> {ok, L};
to_team_member_defense([Data | Other], L) ->
    case to_team_member_defense(Data) of
        NData = #holiday_arena_team_defense_role{} ->
            to_team_member_defense(Other, [NData | L]);
        _ ->
            false
    end.
to_team_member_defense(Data = #holiday_arena_team_defense_role{id = {_, <<"robot">>}}) -> Data;
to_team_member_defense(Data = #holiday_arena_team_defense_role{id = RoleId}) ->
    case role_robot:get_role(RoleId) of
        {ok, Robot = #role_robot{face_update_time = FaceUpdateTime, face_file = FaceFile, m_sprite_tree = #m_sprite_tree{all_attr = SpriteAttr, break_lev = SpriteBreak}, partners = PList, m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}} ->
            #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM),
            TeamPower = formation:get_sys_formation_power(Robot, ?FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM),
            TeamPartners = to_team_partner(Robot, PosInfo),
            {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, HallowsLookIds, HallowsLucky, HallowsSeal} = hallows_lib:get_hallows_info2(Robot, HallowsId),
            HallowRefine = hallows_lib:get_hallows_refine(Robot, HallowsId),
            {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(Robot, ?FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM),
            Data#holiday_arena_team_defense_role{
                formation_type = FormationType
                ,face_update_time = FaceUpdateTime
                ,face_file = FaceFile
                ,hallows_id = HallowsId
                ,hallows_lev = HallowsLev
                ,hallows_skill_lev = HallowsSkillLev
                ,hallows_look_id = HallowsLookId
                ,hallows_lucky = HallowsLucky
                ,hallows_seal = HallowsSeal
                ,hallows_refine = HallowRefine
                ,hallows_all_look_ids = HallowsLookIds

                ,sprite_breka_lev = SpriteBreak
                ,sprite_lev = SpriteLev
                ,sprites = Sprites
                ,sprite_attr = SpriteAttr

                ,partner_infos = TeamPartners
                ,power = TeamPower
                ,break_groups = BreakGroups
            };
        _Err ->
            ?ERR("找不到机器人数据~w err=~w", [RoleId, _Err]),
            false
    end.
% 生成队伍成员伙伴格式
to_team_partner(#role_robot{partners = PartnerList}, PartnerId) ->
    to_team_partner(PartnerList, PartnerId);
to_team_partner(PartnerList, PartnerIds) when is_list(PartnerIds) ->
    [begin
         #partner{bid = Bid, use_skin = SkinId, lev = Lev, dower_skill = DowerSkill, set_skills = SetSkill, break_lev = BreakLev, all_attr = Attr, star = Star, power = Power, resonate_lev = ResonateLev} = lists:keyfind(Id, #partner.id, PartnerList),
         #holiday_arena_team_partners_info{attr = Attr, dower_skill = DowerSkill, set_skill = SetSkill, id = Id, pos = Pos, bid = Bid, lev = Lev,  break_lev = BreakLev, star = Star, power = Power, use_skin = SkinId, resonate_lev = ResonateLev}
     end || #formation_pos{id = Id, pos = Pos} <- PartnerIds].
