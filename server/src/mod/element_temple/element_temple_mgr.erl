%%----------------------------------------------------
%% 元素神殿管理进程
%%
%% @author 
%%----------------------------------------------------
-module(element_temple_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_group/0
]).
-record(state, {}).
-include("common.hrl").
-include("element_temple.hrl").
-include("rank.hrl").
-include("log.hrl").

%% 系统缓存变量
-define(element_temple_info_env, element_temple_info_env).
-define(element_temple_info_env_def_val, #{endtime => 0, current => [], history => []}).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    State = #state{},
    Info = env_info(),
    case maps:get(endtime, Info, 0) of
        0 ->
            init_group();
        EndTime when is_integer(EndTime) ->
            util:set_timer(reset_timer, max(4, EndTime - date:unixtime()), reset)
    end,
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 每周重置
handle_info(reset, State) ->
    Rank = #rank{list = List} = rank_mgr:lookup(?rank_element_temple),
    send_rank_reward(List),
    log_rank:save(Rank),
    rank_mgr:clear([?rank_element_temple]),
    init_group(),
    role_group:apply(world, {element_temple, push_base, []}),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 元素神殿信息
env_info() ->
    sys_env:get(?element_temple_info_env, ?element_temple_info_env_def_val).

%% 保存元素神殿信息
save_env_info(Info) ->
    sys_env:save(?element_temple_info_env, Info).

%% 获取当前匹配的组
get_group() ->
    Info = env_info(),
    maps:get(current, Info, []).

%% 初始化当前组
init_group() ->
    Info = env_info(),
    History = maps:get(history, Info, []),
    Fun = fun(CampId, {CurrentT, HistoryT}) ->
            GroupL = element_temple_data:group(CampId),  %% 所有组
            CampHistoryL = list_util:keyfind(CampId, HistoryT, []),  %% 历史已选组
            CanGroupL = GroupL -- CampHistoryL, %% 本次可选择组
            case CanGroupL of
                [_ | _] ->
                    GroupId = list_util:rand(CanGroupL),
                    NewCurrentT = lists:keystore(CampId, 1, CurrentT, {CampId, GroupId}),
                    NewHistoryT = lists:keystore(CampId, 1, HistoryT, {CampId, [GroupId|CampHistoryL]}),
                    {NewCurrentT, NewHistoryT};
                _ -> %% 若所有组都已选择过，则重新开始
                    GroupId = list_util:rand(GroupL),
                    NewCurrentT = lists:keystore(CampId, 1, CurrentT, {CampId, GroupId}),
                    NewHistoryT = lists:keystore(CampId, 1, HistoryT, {CampId, [GroupId]}),
                    {NewCurrentT, NewHistoryT}
            end
        end,
    {NewCurrent, NewHistory} = lists:foldl(Fun, {[], History}, ?element_camp_list),
    NewEndTime = date:unixtime() + date:week_next_diff([1], {0, 0, 0}),
    NewInfo = Info#{endtime => NewEndTime, current => NewCurrent, history => NewHistory},
    save_env_info(NewInfo),
    util:set_timer(reset_timer, max(4, NewEndTime - date:unixtime()), reset),
    ok.

send_rank_reward([]) ->
    ok;
send_rank_reward([#rank_rc{id = Rid = {_, Sid}, idx = Idx} | Rest]) ->
    case element_temple_data:rank_reward(Idx) of
        Cfg when is_list(Cfg) ->
            catch cluster_lib:cast(Sid, room_feat_mgr, info, [{element_temple_do_feat, Rid, Idx}]),
            catch cluster_lib:cast(Sid, role_weekly_mgr, info, [{element_rank, Rid, Idx}]),
            mail:send(Rid, {?T("元素圣殿探索结算奖励"), color:msg(?T("亲爱的冒险者大人：恭喜您在上周元素圣殿的探索排名中获得了第~ts名的成绩，以下是您的排名奖励!"), [{green, Idx}]), items, Cfg, ?mail_remark_element_temple}),
            send_rank_reward(Rest);
        Undef ->
            ?ERR("未知的元素圣殿奖励id:~w, Idx:~w, Undef:~w", [Rid, Idx, Undef]),
            ok
    end.
