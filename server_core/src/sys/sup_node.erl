%%----------------------------------------------------
%% 游戏区监控树
%%
%% @author yeahoo2000@gmail.com
%%----------------------------------------------------
-module(sup_node).
-behaviour(supervisor).
-export([start_link/1, init/1]).

start_link(Type) ->
    supervisor:start_link({local, ?MODULE}, ?MODULE, [Type, erlang:group_leader()]).

init([Type, Leader]) ->
    {ok, {
            {one_for_one, 50, 1}
            ,[
                {sys_env, {sys_env, start_link, ["env.cfg", Leader]}, transient, 10000, worker, [sys_env]}
                ,{sys_code, {sys_code, start_link, []}, transient, 10000, worker, [sys_code]}
                ,{sys_rand, {sys_rand, start_link, []}, transient, 10000, worker, [sys_rand]}
                ,{sys_boot, {sys_boot, start_link, [Type]}, transient, 10000, worker, [sys_boot]}
            ]
        }
    }.
