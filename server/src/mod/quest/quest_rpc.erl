%%----------------------------------------------------
%% 任务相关RPC调用
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(quest_rpc).
-export(
    [
        handle/3
    ]
).

-include("common.hrl").
-include("role.hrl").
-include("quest.hrl").
-include("link.hrl").
-include("gain.hrl").
-include("trigger.hrl").

%% ----------------------------------------------------
%% 外部接口
%% ----------------------------------------------------

%% 请求任务面板信息
handle(10400, {}, Role) ->
    Quests = quest:list(Role),
    {reply, {Quests}};

%% 接受任务
handle(10402, {QuestId}, Role) ->
    case quest:accept(Role, QuestId) of
        {ok, NRole} ->
            {reply, {?true, <<>>, QuestId}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, QuestId}}
    end;

%% 放弃任务
handle(10405, {QuestId}, Role) ->
    case quest:giveup(QuestId, Role) of
        {ok, NRole} ->
            {reply, {?true, ?T("成功放弃任务"), QuestId}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, QuestId}}
    end;

%% 提交任务
handle(10406, {QuestId}, Role) ->
    role:send_buff_begin(),
    case quest:commit(Role, QuestId) of
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, QuestId}, NRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason, QuestId}}
    end;

%% 已完成的任务列表
%% handle(10412, {Type}, Role = #role{}) ->
%%     List = quest:get_finished(Role, Type),
%%     {reply, {Type, List}};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
