%% ---------------------------------------
%% 活动图标(个人)
%% @author cayleung@gmail.com
%% @author liuwenqiang
%% @end
%% 1、本模块用进程字典存储活动图标，必须在角色进程内部操作
%% 2、登陆过程完成后，客户端会请求活动图标列表；登陆过程不需要发向客户端
%% ---------------------------------------
-module(activity_self).

-export([
        get_activity/1              %% 获取所有、某个活动状态
        ,get_activity/2             %% 获取某个活动的活动状态
        ,send_all_activity/1        %% 向某个客户端发送所有活动状态
        ,set_activity/1             %% 设置活动状态,通知客户端更新活动状态
        ,set_activity/3             %% 设置活动状态,通知客户端更新活动状态
        ,set_activity/2             %% 设置活动状态,通知客户端更新活动状态(第一个参数为false时候不通知客户端，登录时填false)
        ,set_activity/4             %% 设置活动状态,通知客户端更新活动状态(第一个参数为false时候不通知客户端，登录时填false)
        ,activity_data/2            %% 活动 扩展参数初始化
    ]
).

-include("common.hrl").
-include("activity.hrl").
-include("role.hrl").

%% @doc 获取所有/某个活动状态
-spec get_activity(all|non_neg_integer()) -> {error, undefined} | {ok, #activity{}} | {ok, list()}.
get_activity(ActId) when is_integer(ActId) ->
    case get_activity(all) of
        {error, undefined} -> {error, undefined};
        {ok, L} ->
            case lists:keyfind(ActId, #activity.id, L) of
                false -> {error, undefined};
                AC ->
                    %% ?INFO("AC = ~w", [AC]),
                    {ok, AC}
            end
    end;
get_activity(all) ->
    case read_dict() of
        {error, _Reason} -> {error, undefined};
        {ok, L} -> {ok, L}
    end.

%% @doc 获取活动状态
-spec get_activity(non_neg_integer(), status) -> non_neg_integer().
get_activity(ActId, status) ->
    case get_activity(ActId) of
        {error, undefined} -> 0;
        {ok, AC} -> AC#activity.status
    end.

%% @doc 向玩家发送所有活动状态
-spec send_all_activity(#role{}) -> ok.
send_all_activity(Role) ->
    L1 = case get_activity(all) of
        {error, undefined} -> [];
        {ok, L} -> L
    end,
    Now = date:unixtime(),
    L2 = [{AC#activity.id, AC#activity.status, activity_data(AC, Now), AC#activity.ext_args} || AC <- L1],
    %% ?INFO("L2 = ~w", [L2]),
    role:pack_send(Role, 10924, {L2}).

%% @spec set_activity(ActId, StateNum, Data) -> void()
%% @doc 设置活动状态,需要通知客户端更新活动状态(默认通知客户端)
set_activity(ActId, StateNum, Data) ->
    set_activity(push, #activity{id=ActId, status=StateNum, data=Data}).

%% @doc 设置活动状态;IsNeedPush=false时不推送给客户端，其他都推送
-spec set_activity(false | push | #role{}, #activity{} | non_neg_integer(), non_neg_integer(), list()) -> ok.
set_activity(#role{}, ActId, StateNum, Data) ->
    set_activity(push, #activity{id=ActId, status=StateNum, data=Data}),
    ok;
set_activity(ActId, StateNum, Data, ExtList) when is_integer(ActId) andalso is_list(Data) andalso is_list(ExtList) ->
    set_activity(push, #activity{id=ActId, status=StateNum, data=Data, ext_args = ExtList}),
    ok;
set_activity(IsNeedPush, ActId, StateNum, Data) when is_integer(ActId),is_integer(StateNum),is_list(Data)  ->
    set_activity(IsNeedPush, #activity{id=ActId, status=StateNum, data=Data}).

%% @doc 设置活动状态,需要通知客户端(默认通知客户端)
-spec set_activity(#activity{}) -> ok.
set_activity(AC) when is_record(AC, activity) ->
    set_activity(push, AC).

%% @doc 设置活动;IsNeedPush=false时不推送给客户端，其他都推送
-spec set_activity(false | push,  #activity{}) -> ok.
set_activity(IsNeedPush, AC) when is_record(AC, activity) ->
    write_dict(AC),
    case IsNeedPush of
        false -> ignore;
        _ -> role:pack_send(10925, {AC#activity.id, AC#activity.status, activity_data(AC, date:unixtime()), AC#activity.ext_args})
    end.

%% @doc 根据不同活动获取data（发送前对参数初始化
-spec activity_data(#activity{}, non_neg_integer()) -> list().
activity_data(AC, _Now) ->
    AC#activity.data.

%% ==================== 私有函数 =====================

%% 把活动存进程字典
write_dict(AC = #activity{status = Status}) ->
    Result = read_dict(),
    case Result of
        {error, _Reason} -> {error, _Reason};
        {ok, L} ->
            L1 = case Status of
                    ?activity_status_end -> lists:keydelete(AC#activity.id, #activity.id, L);
                    _ -> lists:keystore(AC#activity.id, #activity.id, L, AC)
                 end,
            role:put_dict({activity_self, activity_list}, L1),
            {ok}
    end.

%% 把活动从进程字典读出来
read_dict() ->
    case role:get_dict({activity_self, activity_list}) of
        {ok, undefined} -> {ok, []};
        {ok, Data} -> {ok, Data};
        {error, _Reason} -> {error, _Reason}
    end.
