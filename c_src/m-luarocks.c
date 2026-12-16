#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <limits.h>
#include <sys/stat.h>
#include <errno.h>

int main(int argc, char *argv[])
{
  char exe_path[PATH_MAX];
  char tree_path[PATH_MAX];
  char tree_option[PATH_MAX + 8];
  char *slash;
  ssize_t len;
  struct stat st;
  
  // help
  if(argc != 2)
  {
    fprintf(stderr, "<< m-luarocks - using luarocks for m-lua >>\n\n"
                    "usage: %s <package-name>\n\n", argv[0]);
    return 1;
  }
  
  // get path
  len = readlink("/proc/self/exe", exe_path, sizeof(exe_path) - 1);
  
  if(len == -1)
  {
    perror("m-luarocks: cannot get path");
    return 1;
  }
  
  exe_path[len] = '\0';
  
  // delete program name -> get the path
  slash = strrchr(exe_path, '/');
  
  if(slash == NULL)
  {
    fprintf(stderr, "m-luarocks: path don't work.\n");
    return 1;
  }
  
  *slash = '\0';
  
  // get local lib path
  if(snprintf(tree_path, sizeof(tree_path), "%s/libs", exe_path) >= (int)sizeof(tree_path))
  {
    fprintf(stderr, "m-luarocks: path too long.\n");
    return 1;
  }
  
  // setup libs, if not exist
  if(mkdir(tree_path, 0755) == -1 && errno != EEXIST)
  {
    perror("m-luarocks: cannot make path <libs/>.\n");
    return 1;
  }
  
  // be sure that libs is a path ...
  
  if(stat(tree_path, &st) == -1 || !S_ISDIR(st.st_mode))
  {
    fprintf(stderr, "m-luarocks: target is not a path: %s \n", tree_path);
    return 1;
  }

  if(snprintf(tree_option, sizeof(tree_option), "--tree=%s", tree_path) >= (int)sizeof(tree_option))
  {
    fprintf(stderr, "m-luarocks: path too long.\n");
    return 1;
  }

  printf("Install Luarocks package: %s \n", argv[1]);
  printf("Local Luarocks tree: %s \n\n", tree_path);
  fflush(stdout);
  
  // init luarocks directly
  
  char *args[] = 
  {
    "luarocks",
    "--lua-version=5.4",
    tree_option,    
    "install",
    argv[1],
    NULL
  };
  
  
  execvp("luarocks", args);
  
  // error only if execvp fails
  perror("m-luarocks: Cannot start Luarocks");
  return 127;
}
