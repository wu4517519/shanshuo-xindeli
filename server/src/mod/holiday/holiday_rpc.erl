%%----------------------------------------------------
% 活动RPC
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("holiday.hrl").
-include("holiday_predict.hrl").

%% 所有活动(第一次打开请求)
handle(16601, {}, Role) ->
    case game_lib:is_ios_verify(Role#role.platform) of
        true -> {reply, {[]}};
        _ ->
            {reply, holiday:type_all(Role, all)}
    end;

%% 请求所有活动未领取奖励
handle(16602, {}, Role) ->
    case game_lib:is_ios_verify(Role#role.platform) of
        true -> ok;
        _ ->
            CanGetList = holiday:can_get_reward(Role, all),
            {reply, {CanGetList}}
    end;

%% 子活动
handle(16603, {Bid}, Role) ->
    case game_lib:is_ios_verify(Role#role.platform) of
        true -> ok;
        _ ->
            Reply = holiday:holiday_one(Role, Bid),
            {reply, Reply}
    end;

%% 领取奖励
handle(16604, {Bid, Aim, Arg}, Role) ->
    role:send_buff_begin(),
    case holiday:take(Role, Bid, Aim, Arg) of
        {error, ErrMsg} when is_atom(ErrMsg)->
            util:print_stacktrace(),
            role:send_buff_clean(),
            {reply, {0, ?T("未知错误!")}};
        {error, ErrMsg} ->
            role:send_buff_clean(),
            {reply, {0, ErrMsg}};
        {ok, Msg, Role2} ->
            role:send_buff_flush(),
            holiday_lib:push_holiday_one(Role2, Bid),
            {sync, {?true, Msg}, Role2}
    end;

%% 检查活动是否开启
handle(16605, {BidList}, Role) ->
    case game_lib:is_ios_verify(Role#role.platform) of
        true -> ok;
        _ ->
            Reply = holiday_lib:is_open_list(Role, BidList),
            {reply, {Reply}}
    end;

%% 一批子活动
handle(16620, {Bids}, Role) ->
    case game_lib:is_ios_verify(Role#role.platform) of
        true -> ok;
        _ ->
            Replys = [holiday:holiday_one(Role, Bid) || Bid <- Bids],
            {reply, {Replys}}
    end;

%% 边玩边下奖励状态
handle(16630, {}, Role) ->
    holiday_misc:push_download_info(Role),
    ok;

%% 领取边玩边下奖励
handle(16631, {}, Role) ->
    case holiday_misc:download_reward(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole}
    end;

%% 推送微信公众号状态
handle(16633, {}, Role) ->
    holiday_misc:wechat_reward(Role),
    ok;

%% 点击微信公众号
handle(16634, {}, Role) ->
    {ok, NewRole} = holiday_misc:get_wechat_reward(Role),
    {reply, {}, NewRole};

%% 手机绑定信息
handle(16635, {}, Role) ->
    holiday_misc:push_bind_phone_info(Role),
    ok;

%% 领取手机绑定信息
handle(16636, {Number, Code}, Role) ->
    case holiday_misc:bind_phone_reward(Role, Number, Code) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        ok ->
            {reply, {2, <<>>}}
    end;

%% 抽奖活动详情
handle(16637, {}, Role) ->
    holiday_dial:push_dial_info(Role),
    ok;

%% 抽奖
handle(16638, {Type, Type1}, Role) ->
    case holiday_dial:do_dial(Role, Type, Type1) of
        {false, Reason} ->
            {reply, {?false, Reason, [], [], [], []}};
        {ok, NRole, FristAward, Awards1, Awards2, AwardPosList} ->
            holiday_dial:push_ref_dial_info(NRole, Type),
            {reply, {?true, <<>>, FristAward, Awards1, Awards2, AwardPosList}, NRole}
    end;

%% 抽奖
handle(16640, {Type, Id}, Role) ->
    case holiday_dial:get_award(Role, Type, Id) of
        {false, Reason} ->
            {reply, {?false, Reason, Type}};
        {ok, NRole} ->
            holiday_dial:push_ref_dial_info(NRole, Type),
            {reply, {?true, <<>>, Type}, NRole}
    end;

%% 探宝刷新
handle(16642, {Type}, Role) ->
    case holiday_dial:ref(Role, Type) of
        {false, Reason} ->
            {reply, {?false, Reason, Type}};
        {ok, NRole} ->
            holiday_dial:push_ref_dial_info(NRole, Type),
            {reply, {?true, <<>>, Type}, NRole}
    end;

%% 抽奖2
handle(16643, {Type, Type1}, Role) ->
    case holiday_dial:do_dial(Role, Type, Type1) of
        {false, Reason} ->
            {reply, {?false, Reason, [], [], [], []}};
        {ok, NRole, FristAward, Awards1, Awards2, AwardPosList} ->
            holiday_dial:push_ref_dial_info(NRole, Type),
            {reply, {?true, <<>>, FristAward, Awards1, Awards2, AwardPosList}, NRole}
    end;

%% 抽奖
handle(16650, {Bid}, Role) ->
    case holiday_rule_rank:get_rank_award(Role, Bid) of
        {MyRank, List} ->
            {reply, {MyRank, List}};
        _ ->
            {reply, {0, []}}
    end;

%% 战力飞升礼包信息
handle(16651, {}, Role) ->
    holiday_dime:push_base_info(Role),
    ok;

%% 领取战力飞升礼包奖励
handle(16652, {Id}, Role) ->
    case holiday_dime:get_award(Role, Id) of
        {ok, NewRole} ->
            {sync, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 开服周卡信息
handle(16653, {}, Role) ->
    holiday_new_week_card:push_base_info(Role),
    ok;

%% 领取开服周卡每日奖励
handle(16654, {Id}, Role) ->
    case holiday_new_week_card:get_award(Role, Id) of
        {ok, NewRole} ->
            {sync, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 请求活动商城
handle(16660, {}, Role) ->
    {reply, {holiday_exchange:get_info(Role)}};

%% 请求活动商城
handle(16661, {Bid, Aim, Num}, Role) ->
    case holiday_exchange:buy(Role, Bid, Aim, Num) of
        {ok, BuyNum, NRole} ->
            {reply, {?true, <<>>, Bid, Aim, BuyNum}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, Bid, Aim, 0}}
    end;

%% 满减购买
handle(16665, {Bid, Ids}, Role) ->
    role:send_buff_begin(),
    case holiday_exchange:buy2(Role, Bid, Ids) of
        {false, ErrMsg} ->
            role:send_buff_clean(),
            {reply, {?false, ErrMsg}};
        {ok, Msg, Role2} ->
            role:send_buff_flush(),
            {sync, {?true, Msg}, Role2}
    end;

%% 满减红点判断
handle(16666, {Bid}, Role) ->
    NRole = holiday:point(Role, Bid),
    {ok, NRole};

%% 请求活动转盘信息
handle(16670, {}, Role) ->
    holiday_dial2:info(Role),
    ok;

%% 转盘抽奖
handle(16671, {Count, Flag}, Role) ->
    case holiday_dial2:do_dial(Role, Count, Flag) of
        {false, Reason} ->
            {reply, {?false, Reason, 0, Flag}};
        {ok, NRole, Zid} ->
            {sync, {?true, <<>>, Zid, Flag}, NRole}
    end;

%% 转盘活动客户端播报完成
handle(16672, {}, Role) ->
    holiday_dial2:do_push(Role),
    ok;

%% 转盘活动领取积分奖励
handle(16673, {AwardId}, Role) ->
    case holiday_dial2:get_award(Role, AwardId) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {sync, {?true, <<>>}, NewRole}
    end;

%% 转盘活动日志查看
handle(16674, {Type}, Role) ->
    List = holiday_dial2:get_log(Role, Type),
    {reply, {Type, List}};

%% 转盘活动购买道具
handle(16675, {Num}, Role) ->
    case holiday_dial2:buy(Role, Num) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {sync, {?true, <<>>}, NewRole}
    end;

%% 砸蛋基础信息
handle(16680, {}, Role) ->
    holiday_break_egg:push_base(Role),
    NRole = var:set_list_val(Role, day, ?var_day_holiday_first_login_red_point, ?hd_3024_func_break_egg, 1),
    holiday:push_bid_can_reward(NRole, ?hd_93024_func_break_egg),
    {ok, NRole};

%% 刷新砸蛋
handle(16681, {}, Role) ->
    case holiday_break_egg:refresh(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, ?T("刷新成功")}, NewRole}
    end;

%% 砸蛋
handle(16682, {EggId}, Role) ->
    case holiday_break_egg:break(Role, EggId) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole}
    end;

%% 全部砸蛋
handle(16683, {}, Role) ->
    case holiday_break_egg:auto_break(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole}
    end;

%% 购买锤子
handle(16684, {Num}, Role) ->
    case holiday_break_egg:buy(Role, Num) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole}
    end;

%% 获取日志
handle(16685, {Type}, Role) ->
    List = holiday_break_egg:get_log(Role, Type),
    {reply, {Type, List}};

%% 十星活动置换
handle(16686, {PartnerId, Bid, Expend}, Role) ->
    role:send_buff_begin(),
    case holiday_convert:convert(Role, PartnerId, Bid, Expend) of
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole}
    end;

%% 活动红点
handle(16687, {Bid}, Role) ->
    NRole = holiday:point2(Role, Bid),
    {ok, NRole};

%% 杂货铺信息
handle(16688, {}, Role) ->
    holiday_groupon:get_exchange_info(Role),
    ok;

%% 杂货铺购买
handle(16689, {Id, Num}, Role) ->
    case holiday_groupon:take_exchange(Role, Id, Num) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id, Num}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Id, Num}}
    end;

%% 预言召唤-松果宝藏活动详情
handle(16690, {}, Role) ->
    holiday_predict:push_predict_info(Role),
    ok;

%% 松果刷新
handle(16691, {Type}, Role) ->
    case holiday_predict:ref(Role, Type) of
        {false, Reason} ->
            {reply, {?false, Reason, Type, #holiday_predict_info{}, 0}};
        {ok, NRole, NewInfo, RefCount} ->
            {reply, {?true, <<>>, Type, NewInfo, RefCount}, NRole}
    end;

%% 购买松果币
handle(16692, {Num}, Role) ->
    case holiday_predict:buy_item(Role, Num) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 松果购买
handle(16693, {Type}, Role) ->
    case holiday_predict:buy(Role, Type) of
        {false, Reason} ->
            {reply, {?false, Reason, Type, 0, #holiday_predict_info{}}};
        {ok, NRole, BuyTime, NewInfo} ->
            {reply, {?true, <<>>, Type, BuyTime, NewInfo}, NRole}
    end;

%% 打开松果
handle(16694, {Type}, Role) ->
    case holiday_predict:open(Role, Type) of
        {false, Reason} ->
            {reply, {?false, Reason, Type}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Type}, NRole}
    end;

%% 领取嘉年华奖励
handle(16695, {Code}, Role) ->
    role:send_buff_begin(),
    case holiday:take(Role, 993043, 0, Code) of
        {error, ErrMsg} when is_atom(ErrMsg)->
            util:print_stacktrace(),
            role:send_buff_clean(),
            {reply, {0, ?T("未知错误!")}};
        {error, ErrMsg} ->
            role:send_buff_clean(),
            {reply, {0, ErrMsg}};
        {ok, Msg, Role2} ->
            role:send_buff_flush(),
            holiday_lib:push_holiday_one(Role2, 993043),
            {sync, {?true, Msg}, Role2}
    end;

%% 领取定时奖励
handle(16698, {Id}, Role) ->
    case holiday_time_award:get_award(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
