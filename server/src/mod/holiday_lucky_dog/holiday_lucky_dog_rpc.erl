%%----------------------------------------------------
%%  
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_lucky_dog_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 新春锦鲤活动基础数据
handle(28400, {}, Role) ->
    holiday_lucky_dog_lib:info(Role),
    ok;

%% 领取奖励
handle(28401, {Period}, Role) ->
    case holiday_lucky_dog_lib:award(Role, Period) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 请求红点
handle(28402, {}, Role) ->
    holiday_lucky_dog_lib:push_point(Role),
    ok;

%% 点击图标
handle(28403, {}, Role) ->
    case holiday_lucky_dog_lib:click_ico(Role) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
