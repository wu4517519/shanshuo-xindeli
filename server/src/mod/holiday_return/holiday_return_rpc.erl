%%----------------------------------------------------
%%  回归活动
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_return_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%%%% 基础信息
%%handle(25900, {}, Role) ->
%%    holiday_return:push(Role),
%%    ok;
%%
%%%% 基础信息
%%handle(25901, {}, Role) ->
%%    holiday_return:push_gift(Role),
%%    ok;
%%
%%%% 回归任务信息
%%handle(25910, {}, Role) ->
%%    case holiday_return_feat:info(Role) of
%%        {ok, NRole, NewQuestList, EndTime, CampId} ->
%%            {reply, {NewQuestList, EndTime, CampId}, NRole};
%%        _ ->
%%            ok
%%    end;
%%
%%%% 回归任务领取
%%handle(25912, {Id}, Role) ->
%%    case holiday_return_feat:finish(Role, Id) of
%%        {ok, NewRole} ->
%%            {reply, {?true, <<>>, Id}, NewRole};
%%        {false, Msg} ->
%%            {reply, {?false, Msg, Id}}
%%    end;
%%
%%%% 回归商店信息
%%handle(25913, {}, Role) ->
%%    holiday_return:get_exchange_info(Role),
%%    ok;
%%
%%%% 回归商店购买
%%handle(25914, {Id}, Role) ->
%%    case holiday_return:take_exchange(Role, Id) of
%%        {ok, NewRole} ->
%%            {reply, {?true, <<>>, Id}, NewRole};
%%        {false, Msg} ->
%%            {reply, {?false, Msg, Id}}
%%    end;
%%
%%%% 回归签到信息
%%handle(25915, {}, Role) ->
%%    StatusList = holiday_return_sign:info(Role),
%%    {reply, {StatusList}};
%%
%%%% 领取签到奖励
%%handle(25916, {Day}, Role) ->
%%    case holiday_return_sign:reward(Role, Day) of
%%        {ok, Msg, NewRole} ->
%%            {reply, {?true, Msg, Day}, NewRole};
%%        {false, Msg} ->
%%            {reply, {?false, Msg, Day}}
%%    end;
%%
%%%% 领取签到奖励
%%handle(25917, {}, Role) ->
%%    holiday_return:push_loop_gift(Role),
%%    ok;
%%
%%%% 超值特惠0元购买
%%handle(25918, {PackageId}, Role) ->
%%    case holiday_return:return_discount_zero(Role, PackageId) of
%%        {ok, Msg, NewRole} ->
%%            {reply, {?true, Msg}, NewRole};
%%        {false, Msg} ->
%%            {reply, {?false, Msg}}
%%    end;
%%
%%%% 红点显示
%%handle(25919, {Bid}, Role) ->
%%    NRole = holiday_return:point(Role, Bid),
%%    {ok, NRole};
%%
%%%% 邀请码
%%handle(25920, {}, Role) ->
%%    holiday_return:push_return_code(Role),
%%    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
