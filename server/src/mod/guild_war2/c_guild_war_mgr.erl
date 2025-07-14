%%----------------------------------------------------
%% 公会战管理进程 中央服
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(c_guild_war_mgr).
-behaviour(gen_fsm).
-export([
    m/0
    ,info/1
    ,cast/1
    ,call/1
    ,start_link/0
]).
-export([init/1, handle_event/3, handle_sync_event/4, handle_info/3, terminate/3, code_change/4]).
-export([idle/2, match/2, match_over/2, open/2, finish/2]).
-record(state, {
          ts = 0
          ,timeout = 0
          ,switch = open
         }).
-include("common.hrl").
-include("role.hrl").
-include("guild_war.hrl").

%% @doc GM指令
-spec m() -> ok.
m() ->
    ?INFO("有人输入了下阶段"),
    cluster_lib:cast(center, gen_fsm, send_event, [?MODULE, timeout]).

%% @doc INFO信息请求
info(Info) ->
    ?MODULE ! Info.

%% @doc cast异步请求
cast(Event) ->
    gen_fsm:send_all_state_event(?MODULE, Event).

%% @doc call同步请求
call(Event) ->
    ?GFCALL(?MODULE, Event).

start_link()->
    gen_fsm:start_link({local, ?MODULE}, ?MODULE, [], []).

init([])->
    ?INFO("开始启动"),
    process_flag(trap_exit, true),

    %% 报名信息
    dets:open_file(c_guild_war_sign_group, [{file, "./dets/c_guild_war_sign_group.dets"}, {keypos, 1}, {type, set}]),
    ets:new(c_guild_war_sign_group, [set, named_table, public, {keypos, 1}]),

    Fun =
        fun({GroupId, G}) ->
            NewG = [guild_war_ver:do_ver(G1)||G1<-G],
            guild_war_db:update_ets(c_guild_war_sign_group, {GroupId, NewG}),
            continue
        end,
    dets:traverse(c_guild_war_sign_group, Fun),

    %% 存放公会战匹配结果
    dets:open_file(c_guild_war_match_info, [{file, "./dets/c_guild_war_match_info.dets"}, {keypos, 1}, {type, set}]),
    ets:new(c_guild_war_match_info, [set, named_table, public, {keypos, 1}]),
    Fun2 =
        fun({GroupId, G}) ->
            NewG = [{guild_war_ver:do_ver(G1), guild_war_ver:do_ver(G2)}||{G1, G2}<-G],
            guild_war_db:update_ets(c_guild_war_match_info, {GroupId, NewG}),
            continue
        end,
    dets:traverse(c_guild_war_match_info, Fun2),


    Ms = date:unixtime(ms),
    {Ts, Timeout, StateName} =
    case sys_env:get(guild_war_ver) of
        {Tst, Timeoutt, StateNamet} -> {Tst, Timeoutt, StateNamet};
        _ -> {Ms, state_time(matching_time), idle}
    end,
    sys_env:save(guild_war_ver, {Ts, Timeout, StateName}),

    State = #state{ts = Ts, timeout = Timeout, switch = StateName},
    ?INFO("启动完成"),
    {ok, StateName, State, max(1, Ts + Timeout - Ms)}.

%% @doc 计算当前状态和超时时间
state_time(Key) ->
    Week = date:day_of_the_week(),
    {Hour, Minu, Sec} = time(),
    DaySec = Hour * 3600 + Minu * 60 + Sec,
    {StatWeek, StatSec} = get_time(Week, Key),
    StatTime = next_time(Week, DaySec, StatWeek, StatSec),
    StatTime * 1000.
next_time(Week, Sec, Week, Sec1) when Sec1 > Sec -> Sec1 - Sec; %% 同一天 时间未到
next_time(Week, Sec, Week1, Sec1) when Week1 > Week -> ?day_s(Week1 - Week) + Sec1 - Sec;
next_time(Week, Sec, Week1, Sec1) -> next_time(Week, Sec, Week1 + 7, Sec1).

%% 获取时间
get_time(Week, Key) ->
    case [{W, H, M}||{W, H, M} <- guild_war_data:get_const(Key), Week<W] of
        [{WeekT, Hour, Minu}|_] ->
            {WeekT, Hour * 3600 + Minu * 60};
        _ ->
            [{WeekT, Hour, Minu}|_] =guild_war_data:get_const(Key),
            {WeekT, Hour * 3600 + Minu * 60}
    end.

handle_event(_Event, StateName, State) ->
    continue(StateName, State).

handle_sync_event(_Event, _From, StateName, State) ->
    Reply = ok,
    continue(StateName, Reply, State).

%% 开始控制
handle_info({switch, S}, StateName, State) when S =:= open orelse S =:= close ->
    continue(StateName, State#state{switch = S});

%% 游戏服上传公会数据
handle_info({match_push, {GroupId, List}}, match, State) ->
    case ets:lookup(c_guild_war_sign_group, GroupId) of
        [{_, List2} | _] ->
            DoList = [G || G = #guild_war_sign{gid = Gid} <- List, lists:keyfind(Gid, #guild_war_sign.gid, List2) == false],
            guild_war_db:update_ets(c_guild_war_sign_group, {GroupId, List2 ++ DoList});
        _ ->
            guild_war_db:update_ets(c_guild_war_sign_group, {GroupId, List})
    end,
    continue(match, State);

%% 同步公会战阶段变化
handle_info(sync_status_to_zone, StateName, State = #state{ts = Ts, timeout = TimeOut}) ->
    cluster_lib:cast(all, guild_war_mgr, info, [{sync_status_to_zone, StateName, Ts, TimeOut}]),
    continue(StateName, State);

%% 游戏服请求同步公会战信息
handle_info({sync_data, FromPid}, StateName, State = #state{ts = Ts, timeout = TimeOut}) ->
    %% self() ! sync_status_to_zone,
    FromPid ! {sync_status_to_zone, StateName, Ts, TimeOut},
    continue(StateName, State);

handle_info(_Info, StateName, State) ->
    continue(StateName, State).

terminate(_Reason, _StateName, _State) ->
    ?INFO("开始关闭"),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.
%%--------------------------------------------
%% 状态变化
%%--------------------------------------------

%% 继续下一个状态
continue(StateName, State = #state{ts = Ts, timeout = Timeout}) ->
    Ms = date:unixtime(ms),
    {next_state, StateName, State, max(1, Ts + Timeout - Ms)}.

continue(StateName, Reply, State = #state{ts = Ts, timeout = Timeout}) ->
    Ms = date:unixtime(ms),
    {reply, Reply, StateName, State, max(1, Ts + Timeout - Ms)}.

%% 空闲
idle(timeout, State) ->
    Timeout = ?guild_war_do_match_time * 1000,
    ?INFO("开始进入匹配阶段", []),
    %% 等待上传的时候 先清除ets/dets表
    ets:delete_all_objects(c_guild_war_sign_group),
    dets:delete_all_objects(c_guild_war_sign_group),
    ets:delete_all_objects(c_guild_war_match_info),
    dets:delete_all_objects(c_guild_war_match_info),
    self() ! sync_status_to_zone,
    Ts = date:unixtime(ms),
    sys_env:save(guild_war_ver, {Ts, Timeout, match}),
    continue(match, State#state{ts = Ts, timeout = Timeout});
idle(_Any, State) ->
    continue(idle, State).

%% 匹配
match(timeout, State) ->
    ?INFO("开始进入匹配结果展示阶段", []),
    do_match(),
%%    Timeout = (guild_war_data:get_const(start_time) - ?guild_war_do_match_time) * 1000,
    Timeout = date:next_diff(guild_war_data:get_const(start_time)) * 1000,
    self() ! sync_status_to_zone,
    Ts = date:unixtime(ms),
    sys_env:save(guild_war_ver, {Ts, Timeout, match_over}),
    continue(match_over, State#state{ts = Ts, timeout = Timeout});
match(_Any, State) ->
    continue(match, State).

%% 匹配
match_over(timeout, State) ->
    ?INFO("开始进入战斗阶段", []),
    self() ! sync_status_to_zone,
%%    Timeout = guild_war_data:get_const(end_time) * 1000,
    Timeout = date:next_diff(guild_war_data:get_const(end_time)) * 1000,
    Ts = date:unixtime(ms),
    sys_env:save(guild_war_ver, {Ts, Timeout, open}),
    continue(open, State#state{ts = Ts, timeout = Timeout});
match_over(_Any, State) ->
    continue(match_over, State).

%% 战斗阶段
open(timeout, State) ->
    ?INFO("开始进入结算阶段", []),
    self() ! sync_status_to_zone,
    Ts = date:unixtime(ms),
%%    Timeout = guild_war_data:get_const(clear_time) * 1000,
    Timeout = date:next_diff(guild_war_data:get_const(clear_time)) * 1000,
    sys_env:save(guild_war_ver, {Ts, Timeout, finish}),
    continue(finish, State#state{ts = Ts, timeout = Timeout});
open(_Any, State) ->
    continue(open, State).

%% 结束
finish(timeout, State) ->
    ?INFO("开始进入空闲阶段", []),
    self() ! sync_status_to_zone,
    Ts = date:unixtime(ms),
    Timeout = state_time(matching_time),
    sys_env:save(guild_war_ver, {Ts, Timeout, idle}),
    continue(idle, State#state{ts = Ts, timeout = Timeout});
finish(_Any, State) ->
    continue(finish, State).

%%--------------------------------------------
%% 内部方法
%%--------------------------------------------
%% 匹配处理
do_match() ->
    %% 先按战力分组（4个一组 最多7个一组）
    %% 组内按匹配规则配对
    Guilds = ets:tab2list(c_guild_war_sign_group),
    do_match(Guilds).

do_match([]) -> ok;
do_match([{GroudId, Guilds} | Other]) ->
    Guilds2 = list_util:mkeysort2([{r, #guild_war_sign.avg_power}, {r, #guild_war_sign.lev}], Guilds),
%%    Guilds2 = lists:reverse(lists:keysort(#guild_war_sign.avg_power, Guilds)),
    ?DEBUG("公会战参与匹配数据:~w", [[{Gid, Name, AvgPower, Gid2, Rank, Lev}||#guild_war_sign{gid = Gid, last_matchs = Gid2, gname = Name, avg_power = AvgPower, rank = Rank, lev = Lev}<-Guilds2]]),
%%    Fun = fun(G, {Rank, Acc}) ->
%%        {Rank + 1, [G#guild_war_sign{rank = Rank} | Acc]}
%%    end,
%%    {_, Guilds3} = lists:foldl(Fun, {1, []}, Guilds2),
    List = guild_war:do_match(Guilds2, []),
    ?DEBUG("公会战参与匹配结果:~w", [[{Gid1, AvgPower1, Lev1, Gid2, AvgPower2, Lev2}||{#guild_war_sign{gid = Gid1, avg_power = AvgPower1, lev = Lev1}, #guild_war_sign{gid = Gid2, avg_power = AvgPower2, lev = Lev2}}<-List]]),
    ets:insert(c_guild_war_match_info, {GroudId, List}),
    dets:insert(c_guild_war_match_info, {GroudId, List}),
    do_match(Other).
