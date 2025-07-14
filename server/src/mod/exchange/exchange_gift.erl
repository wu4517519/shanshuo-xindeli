%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 商城礼包相关处理
%%% @end
%%% Created : 25 May 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(exchange_gift).

%% API
-export([
         check_expire/2
         , activate_expire/5
         , del_expire_gift/2
         , expire_rest_num/2
         , zero_flush/1
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("exchange.hrl").
-include("item.hrl").
-include("timer.hrl").

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 检查时效礼包使用条件
check_expire(#role{m_exchange = #m_shop{expire_list = List}}, EId) ->
    case lists:keyfind(EId, #exchange_expire_gift.eid, List) of
        false -> ok;
        _ ->
            {false, ?T("已拥有该礼包，无法重复使用")}
    end.

%% @doc 激活时效礼包
activate_expire(Role = #role{m_exchange = MExchange = #m_shop{expire_list = List}}, EId, ExpireTime, #item{base_id = BaseId, bind = Bind}, Num) ->
    Now = date:unixtime(),
    Timeout = Now + ExpireTime,
    ExpireGift = #exchange_expire_gift{eid = EId, base_id = BaseId, bind = Bind, num = Num, timeout = Timeout},
    NewList = lists:keystore(EId, #exchange_expire_gift.eid, List, ExpireGift),
    NewRole = Role#role{m_exchange = MExchange#m_shop{expire_list = NewList}},
    {ok, NewRole}.

%% @doc 零点刷新
zero_flush(Role = #role{m_exchange = #m_shop{expire_list = List}}) ->
    zero_flush_expire_gift(Role, List).

%% @doc 特惠时效礼包零点刷新
zero_flush_expire_gift(Role, []) -> Role;
zero_flush_expire_gift(Role, [ExpireGift =  #exchange_expire_gift{} | Rest]) ->
    case gain_expire_gift(Role, ExpireGift) of
        {ok, NewRole} ->
            zero_flush_expire_gift(NewRole, Rest);
        _ ->
            zero_flush_expire_gift(Role, Rest)
    end.

%% @doc 获得时效礼包奖励
gain_expire_gift(Role, ExpireGift = #exchange_expire_gift{timeout = Timeout, eid = EId}) ->
    Now = date:unixtime(),
    DiffTime = Timeout - Now,
    if
        DiffTime >= 0 andalso DiffTime < ?day_s -> % 少于1天
            case do_gain_expire_gift(Role, EId, ExpireGift, Now) of
                {ok, GiftRole} ->
                    NewRole = set_expire_gift_timer(GiftRole, EId, DiffTime),
                    {ok, NewRole};
                _ ->
                    ?ERR("[~ts]获取商城特惠时效礼包奖励错误[ExpireGift:~w]", [Role#role.name, ExpireGift]),
                    NewRole = set_expire_gift_timer(Role, EId, DiffTime),
                    {ok, NewRole}
            end;
        DiffTime >= ?day_s ->           % 不少于1天
            do_gain_expire_gift(Role, EId, ExpireGift, Now);
        true ->
            ?ERR("[~ts]获取商城特惠时效礼包奖励错误[ExpireGift:~w]", [Role#role.name, ExpireGift]),
            del_expire_gift(Role, EId)
    end.

do_gain_expire_gift(Role, EId, ExpireGift = #exchange_expire_gift{base_id = BaseId, bind = Bind, num = Num, reward_time = RewardTime}, Now) ->
    ZeroTime = date:unixtime({zero, Now}),
    case ZeroTime =/= RewardTime of
        true ->
            case gift:open_exchange_expire_gift(Role, BaseId, Bind, Num, EId) of
                {ok, GiftRole = #role{m_exchange = MExchange = #m_shop{expire_list = List}}} ->
                    NewExpireGift = ExpireGift#exchange_expire_gift{reward_time = ZeroTime},
                    NewList = lists:keystore(EId, #exchange_expire_gift.eid, List, NewExpireGift),
                    NewRole = GiftRole#role{m_exchange = MExchange#m_shop{expire_list = NewList}},
                    {ok, NewRole};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("已发放过今日奖励")}
    end.

%% @doc 删除过期的特惠时效礼包
del_expire_gift(Role = #role{m_exchange = MExchange = #m_shop{expire_list = List}}, EId) ->
    NewList = lists:keydelete(EId, #exchange_expire_gift.eid, List),
    NewRole = Role#role{m_exchange = MExchange#m_shop{expire_list = NewList}},
    {ok, NewRole}.

%% @doc 特惠时效礼包剩余奖励天数
expire_rest_num(#role{m_exchange = #m_shop{expire_list = List}}, EId) ->
    case lists:keyfind(EId, #exchange_expire_gift.eid, List) of
        #exchange_expire_gift{timeout = Timeout} ->
            Now = date:unixtime(),
            case Now =< Timeout of
                true ->
                    date:day_diff(Now, Timeout);
                false ->
                    0
            end;
        _ ->
            0
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 设置特惠礼包超时定时器
set_expire_gift_timer(Role, EId, Time) ->
    Timeout = erlang:max(Time, 1) * 1000,
    Timer = #timer{id = {exchange_expire_gift, EId}, timeout = Timeout, m = ?MODULE, f = del_expire_gift, a = [EId]},
    role_timer:set(Timer, Role).
