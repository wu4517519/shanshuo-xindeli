%%----------------------------------------------------
%%  精英赛协议处理
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_elite_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("arena_elite.hrl").

%% 请求精英赛基础信息
handle(24900, _Data, Role) ->
    {ok, NRole} = arena_elite_lib:get_info(Role),
    {ok, NRole};

%% 请求对手信息
handle(24901, _Data, Role) ->
    arena_elite_lib:get_rival_info(Role),
    ok;

%% 请求匹配对手
handle(24902, {Type}, Role) ->
    {ok, NRole} = arena_elite_lib:save_is_skip(Role, Type),
    arena_elite_lib:match(NRole),
    {ok, NRole};

%% 挑战对手
handle(24903, _Data, Role) ->
     case arena_elite_lib:auto_combat(Role) of
         {ok, NRole} ->
             {reply, {?true, <<>>}, NRole};
         _ ->
             {reply, {?false, <<>>}}
     end;

%% 购买挑战次数
handle(24904, _Data, Role) ->
    case arena_elite_lib:buy_count(Role) of
        {ok, NRole, DayCount, BuyCount} ->
            {reply, {?true, <<>>, DayCount, BuyCount}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, 0, 0}}
    end;

%% 请求精英赛是否开战
handle(24905, _Data, Role) ->
    {ok, NRole} = arena_elite_lib:push_combat_state(Role),
    {ok, NRole};

%%%% 请求精英赛当前赛季排行榜
%%handle(24910, _Data, Role) ->
%%    arena_elite_lib:push_rank_info(Role),
%%    ok;

%% 请求精英赛当前赛季排行榜
handle(24910, _Data, _Role) ->
    ZoneList = arena_elite_mgr:get_zone_info(),
    {reply, {ZoneList}};

%% 请求精英赛当前赛季排行榜
handle(24911, {Period, Start, End, ZoneId}, Role) ->
    arena_elite_lib:push_old_rank_info(Role, Period, Start, End, ZoneId),
    ok;

%% 请求精英赛领取等级奖励
handle(24915, {Lev}, Role) ->
    case arena_elite_lib:get_lev_award(Role, Lev) of
        {ok, NRole, L} ->
            {reply, {?true, <<>>, L}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, []}}
    end;

%% 请求精英赛功能阵法
handle(24920, {Type}, Role) ->
    case arena_elite_lib:get_formation_sys(Role, Type) of
        {ok, NRole, L} ->
            {reply, {Type, L}, NRole};
        _ ->
            {reply, {Type, []}}
    end;

%% 设置精英赛功能阵法
handle(24921, {Type, List}, Role) ->
    case arena_elite_lib:set_formation_sys(Role, Type, List) of
        {ok, NRole} ->
            {ok, NewRole} = role_misc:calc_power(NRole),
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 请求日志
handle(24930, {Type}, Role) ->
    arena_elite_lib:get_log(Role, Type),
    ok;

%% 请求日志详细
handle(24931, {Type, LogId}, Role) ->
    arena_elite_lib:get_log_info(Role, Type, LogId),
    ok;

%% 请求记录数据
handle(24940, {Period}, Role) ->
    arena_elite_share:look_log(Role, Period),
    ok;

%% 精英赛战绩分享协议
handle(24941, {Channel}, Role) ->
    case arena_elite_share:share(Role, Channel) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            {reply, {?true, ?T("")}}
    end;

%% 精英赛查看分享协议
handle(24942, {Id, SrvId, Period}, _Role) ->
    arena_elite_share:look_share(SrvId, Id, Period),
    ok;

%% 查看精英赛宣言
handle(24945, {}, Role) ->
    List = arena_elite_manifesto:get_manifesto(Role),
    {reply, {List}};

%% 保存精英赛宣言
handle(24946, {List}, Role) ->
    NewRole = arena_elite_manifesto:set_manifesto(Role, List),
    {reply, {?true, ?T("保存成功")}, NewRole};

%% 客户端播报宣言完成
handle(24950, {}, Role) ->
    NewRole =
        case arena_elite_lib:do_combat2(Role) of
            {ok, NRole} -> NRole;
            _ -> Role
        end,
    {ok, NewRole};

%% 请求段位赛战令基本信息
handle(24952, {}, Role) ->
    arena_elite_war_order:push_base(Role),
    ok;

%% 领取等级礼包
handle(24953, {Lev}, Role) ->
    case arena_elite_war_order:take_lev_reward(Role, Lev) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 是否弹出提示框
handle(24955, {}, Role = #role{m_arena_elite_war_order = #m_arena_elite_war_order{period_day = PeriodDay}}) ->
    IsPop = var:get_var(Role, day, ?var_day_arena_elite_war_order_pop, ?true),
    NRole = var:set_var(Role, day, ?var_day_arena_elite_war_order_pop, ?false),
    {reply, {IsPop, PeriodDay}, NRole};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
