%%----------------------------------------------------
%%  宠物出行
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(home_pet_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("home_pet.hrl").

%% 宠物出行基础信息
handle(26100, {}, Role) ->
    home_pet_lib:info(Role),
    ok;

%% 请求精力值
handle(26101, {}, Role) ->
    home_pet_lib:push_vigor(Role),
    ok;

%% 宠物改名
handle(26102, {Name}, Role = #role{m_home_pet = #m_home_pet{rename_count = Count}}) ->
    case home_pet_lib:set_name(Role, Name) of
        {ok, NRole, NName, NCount} ->
            {reply, {?true, ?T("改名成功"), NName, NCount}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, <<>>, Count}}
    end;

%% 宠物交互
handle(26103, {Type}, Role) ->
    case home_pet_lib:dialogue(Role, Type) of
        {ok, NewRole, RandId, Flag, DayTalk, DayFeed, NVigor} ->
            {reply, {?true, <<>>, RandId, Flag, DayTalk, DayFeed, NVigor}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, 0, 0, 0, 0, 0}}
    end;

%% 宠物交互支付道具
handle(26104, _, Role) ->
    case home_pet_lib:dialogue_pay(Role) of
        {ok, NRole, NVigor, DayTalk, DayFeed} ->
            {reply, {?true, <<>>, NVigor, DayTalk, DayFeed}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, 0, 0, 0}}
    end;

%% 请求所有宠物事件
handle(26105, {}, Role) ->
    home_pet_lib:push_evt(Role),
    ok;

%% 宠物事件奖励领取
handle(26106, {EvtId}, Role) ->
    case home_pet_lib:evt_reward(Role, EvtId) of
        {ok, NRole, Awards} ->
            {reply, {?true, <<>>, 0, Awards, EvtId}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, 0, [], EvtId}}
    end;

%% 行囊设置
handle(26107, {Items}, Role) ->
    case home_pet_lib:set_items(Role, Items) of
        {ok, NRole} ->
            {reply, {?true, ?T("设置成功"), Items}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, []}}
    end;

%% 请求所有宠物事件
handle(26109, {}, Role) ->
    home_pet_lib:push_all_evt(Role),
    ok;

%% 请求珍宝图鉴数据
handle(26110, {}, Role) ->
    home_pet_lib:push_all_acc_items(Role),
    ok;

%% 请求相册/日记数据
handle(26111, {Type}, Role) ->
    home_pet_lib:push_all_photos(Role, Type),
    ok;

%% 删除相册/日记数据
handle(26113, {Type, Id}, Role) ->
    case home_pet_lib:del_all_photos(Role, Type, Id) of
        {ok, NRole} ->
            {reply, {?true, ?T("删除成功"), Type, Id}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, Type, Id}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
