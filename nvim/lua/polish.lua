--if true then return end -- WARN: REMOVE THIS LINE TO ACTIVATE THIS FILE

vim.opt.fileencodings = "ucs-bom,utf-8,gbk,gb2312,cp936,latin1"
require("theme").setup()
-- This will run last in the setup process.
-- This is just pure lua so anything that doesn't
-- fit in the normal config locations above can go here
