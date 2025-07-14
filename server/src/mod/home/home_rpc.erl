%%----------------------------------------------------
%%  家园
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(home_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("endless.hrl").
-include("home.hrl").
-include("var.hrl").

%% 进入家园
handle(26001, {Floor}, Role) ->
    case home:enter(Role, Floor) of
        {ok, CliData} ->
            {reply, CliData};
        {ok, NRole, CliData} ->
            {reply, CliData, NRole};
        {false, Msg} ->
            notice:alert(Msg),
            ok
    end;

%% 摆放家具
handle(26002, {WallBid, LandBid, List, Floor}, Role = #role{m_home = #m_home{soft = OldSoft}}) ->
    case role_misc:check_cd(rpc_26002, 800) of
        true ->
            role:send_buff_begin(),
            case home:put_furniture(Role, WallBid, LandBid, List, Floor) of
                {false, Msg} ->
                    role:send_buff_clean(),
                    {reply, {?false, Msg, OldSoft, WallBid, LandBid, List, Floor, 0, 0, [], 0}};
                {ok, NRole, NewSoft, MaxSoftFloor, MaxSumSoft, OtherBid, MaxFloorSoft} ->
                    role:send_buff_flush(),
                    {reply, {?true, ?T("保存成功"), NewSoft, WallBid, LandBid, List, Floor, MaxSoftFloor, MaxSumSoft, OtherBid, MaxFloorSoft}, NRole}
            end;
        _ ->
            {reply, {?false, ?T("操作频繁，请稍候"), OldSoft, WallBid, LandBid, List, Floor, 0, 0, [], 0}}
    end;

%% 访问别人家园
handle(26003, {Rid, SrvId, Floor}, Role) ->
    case role_misc:check_cd(rpc_26003, 1000) of
        true ->
            case home:visit(Role, {Rid, SrvId}, Floor) of
                {false, Msg} ->
                    {reply, {?false, Msg, Rid, SrvId, <<>>, 0, 0, 0, 0, 0, 0, [], [], <<>>, Floor}};
                {ok, NRole, CliData} ->
                    {reply, CliData, NRole}
            end;
        _ ->
            {reply, {?false, <<>>, Rid, SrvId, <<>>, 0, 0, 0, 0, 0, 0, [], [], <<>>, Floor}}
    end;

%% 推送当前外观信息
handle(26004, {}, Role) ->
    home:push_info(Role),
    ok;

%% @doc 外观使用
handle(26005, {Id}, Role) ->
    case home:use_look(Role, Id) of
        {ok, NRole} ->
            {reply, {?true, ?T("更换成功"), Id}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, 0}}
    end;

%% 激活外观
handle(26006, {Id}, Role) ->
    case home:activate_look(Role, Id) of
        {ok, NRole} ->
            {reply, {?true, ?T("购买成功"), Id}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, 0}}
    end;

%% 初始设置形象
handle(26007, {Id}, Role) ->
    case home:first_choose(Role, Id) of
        {ok, NRole} ->
            {reply, {?true, <<>>, Id}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, 0}}
    end;

%% 随机访问列表
handle(26009, {}, Role) ->
    case home:rand_list(Role) of
        {ok, NRole, NewRandList} ->
            {reply, {NewRandList}, NRole};
        {false, OldRandList} ->
            {reply, {OldRandList}}
    end;

%% 日志
handle(26010, {}, Role = #role{id = RoleId}) ->
    home:get_log(Role),
    var:update_role_var_list(RoleId, other, [{del, ?var_role_var_home_visit}]),
    ok;

%% 修改名字
handle(26011, {HomeName}, Role) ->
    case home:rename(Role, HomeName) of
        {false, Msg} ->
            {reply, {?false, Msg, HomeName}};
        {ok, NRole, NewHomeName} ->
            {reply, {?true, <<>>, NewHomeName}, NRole}
    end;

%% 套装奖励情况
handle(26013, {}, Role) ->
    home:push_set_list(Role),
    ok;

%% 领取套装奖励
handle(26014, {RewardId}, Role) ->
    case home:take_set_reward(Role, RewardId) of
        {false, Msg} ->
            {reply, {?false, Msg, RewardId}};
        {ok, NRole} ->
            {reply, {?true, <<>>, RewardId}, NRole}
    end;

%% 领取家园挂机奖励
handle(26016, {}, Role) ->
    case home:take_hook_items(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 第一次进入家园
handle(26017, {}, Role) ->
    IsFirst = util:if_true(home:check_open(Role), ?true, ?false),
    {reply, {IsFirst}};

%% 是否有红点
handle(26018, {}, Role) ->
    home:push_red_point(Role),
    ok;

%% 已点赞过的角色ID
handle(26019, {}, #role{m_home = #m_home{worship_list = List}}) ->
    {reply, {List}};

%% 获取排行数据
handle(26020, {}, Role) ->
    {MyRank, MyScore, RankList} = home:get_ranks(Role),
    {reply, {MyRank, MyScore, RankList}};

%% 修改主居室
handle(26021, {MainFloor}, Role) ->
    case home:set_main_floor(Role, MainFloor) of
        {ok, NRole, NewMaxSoftFloor} ->
            {reply, {?true, <<>>, MainFloor, NewMaxSoftFloor}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, MainFloor, 0}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
