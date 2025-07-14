%%----------------------------------------------------
%  调查问卷管理进程
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(questionnaire_mgr).
-behaviour(gen_server).
-export([reload/0]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("questionnaire.hrl").

%% @doc 数据重载处理
reload() -> ?MODULE ! reload.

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
    ets:new(questionnaire_total, [set, named_table, public, {keypos, #questionnaire_total.id}]),
    ets:new(questionnaire, [set, named_table, public, {keypos, 1}]),
    load(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 问卷变化
handle_info({quest, Id}, State) ->
    Now = date:unixtime(),
    case ets:lookup(questionnaire_total, Id) of 
        [#questionnaire_total{start_time = StartTime}] when StartTime > Now ->
            util:set_timer({quest, Id}, min(864000, StartTime - Now), {quest, Id});
        [#questionnaire_total{end_time = EndTime}] when EndTime > Now ->
            questionnaire:push_status(all),
            util:set_timer({quest, Id}, min(864000, EndTime - Now), {quest, Id});
        [#questionnaire_total{end_time = EndTime}] when Now - EndTime >= 3600 ->
            ets:delete(questionnaire_total, Id),
            ets:delete(questionnaire, Id);
        [#questionnaire_total{}]  ->
            questionnaire:push_status(all),
            util:set_timer({quest, Id}, 3601, {quest, Id}),
            ok;
        _ -> skip 
    end,
    {noreply, State};

%% 数据重载处理
handle_info(reload, State) ->
    ?INFO("数据重载", []),
    load(),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 数据加载
load() ->
    ets:delete_all_objects(questionnaire_total),
    ets:delete_all_objects(questionnaire),
    Now = date:unixtime(),
    case db:get_all("select quest_id, quest_title, memo, guide, welcome, mail_title, mail_content, reward_content, min_lv, max_lv, recharge_min, recharge_max, start_time, end_time from mod_questionnaire where quest_status=1 and end_time > ?", [Now]) of
        {ok, L} -> do_load(L, Now);
        _ -> skip 
    end.
do_load([], _Now) -> ok;
do_load([[Id, Title, Memo, Guide, Welcome, MailTitle, MailContent, RewardContent, MinLev, MaxLev, RechargeMin, RechargeMax, StartTime, EndTime] | T], Now) ->
    case db:get_all("select id, sort, topic_type, specific_type, must, options, title, jump, topic, option_list from mod_questionnaire_son where quest_id = ?", [Id]) of 
        {ok, L} ->
            Fun = 
            fun([Id1, Sort, TopicType, SpecificType, Must, Options, Title1, Jump, Topic, OptionList]) ->
                #questionnaire{id = Id1, sort = Sort, title = Title1, topic_type = TopicType, specific_type = SpecificType, must = Must, option = Options, jump = Jump, topic = Topic, option_list = OptionList}
            end,
            L1 = [Fun(I) || I <- L],
            Quest = #questionnaire_total{
                       id = Id
                       ,title = Title 
                       ,memo = Memo 
                       ,guide = Guide 
                       ,welcome = Welcome 
                       ,mail_title = MailTitle 
                       ,mail_content = MailContent 
                       ,rewards = util:binary_to_term(RewardContent)
                       ,min_lev = MinLev
                       ,max_lev = MaxLev
                       ,recharge_min = RechargeMin
                       ,recharge_max = RechargeMax
                       ,start_time = StartTime
                       ,end_time = EndTime
                      },
            ?INFO("加载题目[~w:~ts]成功", [Id, Title]),
            if 
                StartTime > Now -> 
                    util:set_timer({quest, Id}, min(864000, StartTime - Now), {quest, Id});
                EndTime > Now ->
                    util:set_timer({quest, Id}, min(864000, EndTime - Now), {quest, Id});
                true -> skip 
            end,
            ets:insert(questionnaire_total, Quest),
            ets:insert(questionnaire, {Id, L1});
        _Err ->
            ?ERR("加载题目[~w:~ts]出错:~w", [Id, Title, _Err])
    end,
    do_load(T, Now).
