%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 伙伴召唤
%%% @end
%%% Created : 14 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(recruit_rpc).

-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("trigger.hrl").

%% 召唤池列表
handle(23200, {}, Role) ->
    {ok, Info, NewRole} = recruit:info(Role),
    {reply, Info, NewRole};

%% 召唤
handle(23201, {GroupId, Times, Type}, Role) ->
    role:send_buff_begin(),
    case recruit:draw(Role, GroupId, Times, Type) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {ok, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            notice:alert(Role, Msg),
            ok
    end;

%% 领取召唤分享奖励
handle(23203, {}, Role) ->
    case recruit:shared_reward(Role) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, ?true, ?true}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, 0, 0}}
    end;

%% 请求召唤福利活动数据
handle(23210, {}, Role) ->
    recruit_award:info(Role),
    ok;

%% 请求召唤福利活动数据
handle(23211, {AwardId}, Role) ->
    case recruit_award:award(Role, AwardId) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 召唤
handle(23213, {GroupId}, Role) ->
    role:send_buff_begin(),
    case recruit_high:draw(Role, GroupId, 1) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {ok, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            notice:alert(Role, Msg),
            ok
    end;

%% 置换英雄状态
handle(23214, {}, Role) ->
    recruit_convert:push_info(Role),
    ok;

%% 置换英雄
handle(23215, {PartnerId, Action}, Role) ->
    case recruit_convert:convert(Role, PartnerId, Action) of
        {ok, NewRole} ->
            recruit_convert:push_info(NewRole),
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}};
        {false, Msg, NewRole} ->
            recruit_convert:push_info(NewRole),
            {reply, {?false, Msg}, NewRole}
    end;

%% 推送活动基础数据
handle(23216, {}, Role) ->
    recruit_holiday:push_base(Role),
    ok;

%% 活动召唤
handle(23217, {Times, Type}, Role) ->
    role:send_buff_begin(),
    case recruit_holiday:draw(Role, Times, Type) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {ok, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            notice:alert(Role, Msg),
            ok
    end;

%% 领取礼包
handle(23218, {}, Role) ->
    role:send_buff_begin(),
    case recruit_holiday:take_reward(Role) of
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole}
    end;

%% 英雄试玩
handle(23219, {Bid}, Role) ->
    case recruit_holiday:trial_partner(Bid, Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            NewRole = role_trigger:fire(#evt_recruit_trial_partner{bid = Bid}, Role),
            {reply, {?true, <<>>}, NewRole}
    end;

%% 推送活动基础数据
handle(23220, {}, Role) ->
    recruit_holiday_elite:push_base(Role),
    ok;

%% 活动召唤
handle(23221, {Times, Type}, Role) ->
    role:send_buff_begin(),
    case recruit_holiday_elite:draw(Role, Times, Type) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {ok, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            notice:alert(Role, Msg),
            ok
    end;

%% 领取礼包
handle(23222, {}, Role) ->
    role:send_buff_begin(),
    case recruit_holiday_elite:take_reward(Role) of
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole}
    end;

%% 推送自选许愿英雄活动基础数据
handle(23230, {}, Role) ->
    recruit_holiday_lucky:push_base(Role),
    ok;

%% 自选许愿英雄活动召唤
handle(23231, {Times, Type}, Role) ->
    role:send_buff_begin(),
    case recruit_holiday_lucky:draw(Role, Times, Type) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {ok, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            notice:alert(Role, Msg),
            ok
    end;

%% 领取自选许愿英雄礼包
handle(23232, {AwardId, SelfId}, Role) ->
    role:send_buff_begin(),
    case recruit_holiday_lucky:take_reward(Role, AwardId, SelfId) of
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg, AwardId, SelfId}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, AwardId, SelfId}, NRole}
    end;

%% 自选许愿英雄活动设置许愿英雄
handle(23233, {LuckyIds}, Role) ->
    case recruit_holiday_lucky:set_lucky_sprites(Role, LuckyIds) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 打开先知水晶请求
handle(23234, {}, Role) ->
    case recruit_high:open(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 当日是否打开过先知水晶（用于红点）
handle(23235, {}, Role) ->
    recruit_high:is_open(Role),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
